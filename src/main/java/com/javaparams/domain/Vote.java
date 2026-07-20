package com.javaparams.domain;

import java.time.LocalDateTime;
import java.util.Objects;

import com.fasterxml.jackson.annotation.JsonInclude;

/**
 * A single "like" cast by a user on a parameter. Plain POJO persisted as JSON by
 * {@link com.javaparams.repo.JsonDatabase}, which assigns the {@code id}.
 */
@JsonInclude(JsonInclude.Include.NON_NULL)
public class Vote {

	private Long id;
	private Long parameterId;
	private String username;
	private LocalDateTime votedAt;

	public Vote() {}

	public Vote(Long parameterId, String username) {
		this.parameterId = parameterId;
		this.username = username;
		this.votedAt = LocalDateTime.now();
	}

	public Long getId() {
		return id;
	}

	public void setId(Long id) {
		this.id = id;
	}

	public Long getParameterId() {
		return parameterId;
	}

	public void setParameterId(Long parameterId) {
		this.parameterId = parameterId;
	}

	public String getUsername() {
		return username;
	}

	public void setUsername(String username) {
		this.username = username;
	}

	public LocalDateTime getVotedAt() {
		return votedAt;
	}

	public void setVotedAt(LocalDateTime votedAt) {
		this.votedAt = votedAt;
	}

	@Override
	public boolean equals(Object o) {
		if (!(o instanceof Vote vote)) return false;
        return Objects.equals(id, vote.id);
	}

	@Override
	public int hashCode() {
		return Objects.hashCode(id);
	}
}
