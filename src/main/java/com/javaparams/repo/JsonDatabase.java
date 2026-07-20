package com.javaparams.repo;

import java.io.IOException;
import java.io.UncheckedIOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.AtomicMoveNotSupportedException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.util.ArrayList;
import java.util.List;
import java.util.Objects;
import java.util.Optional;
import java.util.concurrent.atomic.AtomicLong;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.core.io.Resource;
import org.springframework.stereotype.Component;

import com.javaparams.domain.Parameter;
import com.javaparams.domain.Vote;

import jakarta.annotation.PostConstruct;
import tools.jackson.databind.SerializationFeature;
import tools.jackson.databind.json.JsonMapper;

/**
 * A tiny JSON-file "database": the whole dataset (parameters + votes) lives in
 * one JSON file. It is loaded into memory on startup, seeded from
 * {@code db/catalog.json} the first time the file does not exist, and rewritten
 * atomically on every change. All access is guarded by a single lock, which is
 * plenty for this low-traffic app.
 */
@Component
public class JsonDatabase {

    private static final Logger log = LoggerFactory.getLogger(JsonDatabase.class);

    private final JsonMapper mapper = JsonMapper.builder()
            .enable(SerializationFeature.INDENT_OUTPUT)
            .build();

    private final Object lock = new Object();
    private final Path file;
    private final Resource seedCatalog;

    private List<Parameter> parameters = new ArrayList<>();
    private List<Vote> votes = new ArrayList<>();
    private final AtomicLong voteSeq = new AtomicLong(0);

    public JsonDatabase(@Value("${javaparams.db.file:./javaparams-db.json}") String file,
                        @Value("${javaparams.seed.catalog:classpath:db/catalog.json}") Resource seedCatalog) {
        this.file = Path.of(file);
        this.seedCatalog = seedCatalog;
    }

    @PostConstruct
    void load() {
        synchronized (lock) {
            if (Files.exists(file)) {
                DbData data = read(file);
                parameters = data.parameters != null ? data.parameters : new ArrayList<>();
                votes = data.votes != null ? data.votes : new ArrayList<>();
                log.info("Loaded {} parameters and {} votes from JSON database {}.",
                        parameters.size(), votes.size(), file.toAbsolutePath());
            } else {
                parameters = seedParameters();
                votes = new ArrayList<>();
                persist();
                log.info("Seeded {} parameters into new JSON database {}.",
                        parameters.size(), file.toAbsolutePath());
            }
            long maxVoteId = votes.stream()
                    .map(Vote::getId).filter(Objects::nonNull)
                    .mapToLong(Long::longValue).max().orElse(0L);
            voteSeq.set(maxVoteId);
        }
    }

    // ---------- Parameters ----------

    public long parameterCount() {
        synchronized (lock) {
            return parameters.size();
        }
    }

    public List<Parameter> allParameters() {
        synchronized (lock) {
            return new ArrayList<>(parameters);
        }
    }

    public Optional<Parameter> findParameter(Long id) {
        synchronized (lock) {
            return parameters.stream().filter(p -> Objects.equals(p.getId(), id)).findFirst();
        }
    }

    public List<Parameter> topByLikes(int limit) {
        synchronized (lock) {
            return parameters.stream()
                    .sorted((a, b) -> Long.compare(likes(b), likes(a)))
                    .limit(limit)
                    .toList();
        }
    }

    public List<Parameter> parametersWithLikesOver(int threshold) {
        synchronized (lock) {
            return parameters.stream().filter(p -> likes(p) > threshold).toList();
        }
    }

    public void saveParameter(Parameter parameter) {
        synchronized (lock) {
            for (int i = 0; i < parameters.size(); i++) {
                if (Objects.equals(parameters.get(i).getId(), parameter.getId())) {
                    parameters.set(i, parameter);
                    persist();
                    return;
                }
            }
            parameters.add(parameter);
            persist();
        }
    }

    // ---------- Votes ----------

    public boolean voteExists(Long parameterId, String username) {
        synchronized (lock) {
            return votes.stream().anyMatch(v ->
                    Objects.equals(v.getParameterId(), parameterId)
                            && Objects.equals(v.getUsername(), username));
        }
    }

    public Vote saveVote(Vote vote) {
        synchronized (lock) {
            if (vote.getId() == null) {
                vote.setId(voteSeq.incrementAndGet());
            }
            votes.add(vote);
            persist();
            return vote;
        }
    }

    public void deleteVote(Long parameterId, String username) {
        synchronized (lock) {
            boolean removed = votes.removeIf(v ->
                    Objects.equals(v.getParameterId(), parameterId)
                            && Objects.equals(v.getUsername(), username));
            if (removed) {
                persist();
            }
        }
    }

    // ---------- internals ----------

    private static long likes(Parameter p) {
        return p.getTotalLikes() == null ? 0L : p.getTotalLikes();
    }

    private List<Parameter> seedParameters() {
        try {
            Parameter[] seed = mapper.readValue(
                    seedCatalog.getContentAsString(StandardCharsets.UTF_8), Parameter[].class);
            return new ArrayList<>(List.of(seed));
        } catch (IOException e) {
            throw new UncheckedIOException("Failed to read seed catalog " + seedCatalog, e);
        }
    }

    private DbData read(Path path) {
        try {
            return mapper.readValue(Files.readString(path), DbData.class);
        } catch (IOException e) {
            throw new UncheckedIOException("Failed to read JSON database " + path, e);
        }
    }

    /** Write the whole database to a temp file and atomically move it into place. */
    private void persist() {
        try {
            String json = mapper.writeValueAsString(new DbData(parameters, votes));
            Path parent = file.toAbsolutePath().getParent();
            if (parent != null) {
                Files.createDirectories(parent);
            }
            Path tmp = file.resolveSibling(file.getFileName() + ".tmp");
            Files.writeString(tmp, json);
            try {
                Files.move(tmp, file, StandardCopyOption.REPLACE_EXISTING, StandardCopyOption.ATOMIC_MOVE);
            } catch (AtomicMoveNotSupportedException ex) {
                Files.move(tmp, file, StandardCopyOption.REPLACE_EXISTING);
            }
        } catch (IOException e) {
            throw new UncheckedIOException("Failed to write JSON database " + file, e);
        }
    }

    /** On-disk shape of the JSON database file (public for native reflection hints). */
    public static class DbData {
        public List<Parameter> parameters = new ArrayList<>();
        public List<Vote> votes = new ArrayList<>();

        public DbData() {}

        public DbData(List<Parameter> parameters, List<Vote> votes) {
            this.parameters = parameters;
            this.votes = votes;
        }
    }
}
