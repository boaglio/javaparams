package com.javaparams.repo;

import java.util.List;
import java.util.Optional;

import org.springframework.stereotype.Repository;

import com.javaparams.domain.Parameter;

/**
 * Parameter access backed by the {@link JsonDatabase}. Keeps the method names the
 * rest of the app already used against the former Spring Data JPA repository.
 */
@Repository
public class ParameterRepository {

    private final JsonDatabase db;

    public ParameterRepository(JsonDatabase db) {
        this.db = db;
    }

    public long count() {
        return db.parameterCount();
    }

    public List<Parameter> findAll() {
        return db.allParameters();
    }

    public Optional<Parameter> findById(Long id) {
        return db.findParameter(id);
    }

    public void save(Parameter parameter) {
        db.saveParameter(parameter);
    }

    public List<Parameter> findTop12ByOrderByTotalLikesDesc() {
        return db.topByLikes(12);
    }

    public List<Parameter> findByTotalLikesGreaterThan(int likes) {
        return db.parametersWithLikesOver(likes);
    }
}
