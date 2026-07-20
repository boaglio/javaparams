package com.javaparams.repo;

import org.springframework.stereotype.Repository;

import com.javaparams.domain.Vote;

/**
 * Vote access backed by the {@link JsonDatabase}. Keeps the method names the rest
 * of the app already used against the former Spring Data JPA repository.
 */
@Repository
public class VoteRepository {

    private final JsonDatabase db;

    public VoteRepository(JsonDatabase db) {
        this.db = db;
    }

    public boolean existsByParameterIdAndUsername(Long parameterId, String username) {
        return db.voteExists(parameterId, username);
    }

    public void deleteByParameterIdAndUsername(Long parameterId, String username) {
        db.deleteVote(parameterId, username);
    }

    public Vote save(Vote vote) {
        return db.saveVote(vote);
    }
}
