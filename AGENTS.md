# AGENTS.md

Guidance for AI coding agents working in the **javaparams** repository.

## Project overview

**Java Params** is a small Spring Boot web app that serves a curated, community-liked guide of JVM parameters. Users browse the most-liked parameters publicly, log in with GitHub (OAuth2), and "like" parameters (one vote per user). It exposes both a Thymeleaf-rendered page and a JSON REST API.

Live demo: https://javaparams.herokuapp.com/ · Source: https://github.com/boaglio/javaparams

## Tech stack

- **Java 25**, **Spring Boot 4.1.4** (`spring-boot-starter-parent`; runs on Spring Framework 7 / Security 7)
- **Maven** (use the wrapper: `./mvnw`)
- **Spring MVC** (REST) + **Thymeleaf** (server-side templates, with `thymeleaf-extras-springsecurity6`)
- **Spring Data JPA** / Hibernate over an **H2** database (file-based in prod, in-memory for tests)
- **Spring Security** with **OAuth2 login via GitHub**
- **Spring Boot Actuator** for health/info/mappings endpoints
- **WebJars** (Bootstrap 5.3.5, jQuery 3.7.1) for front-end assets
- **JUnit 5**, **Mockito**, **spring-security-test**, **spring-boot-starter-webmvc-test** (Boot 4 MockMvc slice) for testing

## Layout

```
src/main/java/com/javaparams/
  JavaparamsApplication.java      # Spring Boot entry point
  api/            # @RestController JSON endpoints (ParameterAPI, ParameterLikesApi)
  controller/     # @Controller MVC / Thymeleaf (LoginController)
  domain/         # JPA entities (Parameter, Vote)
  repo/           # Spring Data JPA repositories (ParameterRepository, VoteRepository)
  config/         # Security, config properties
src/main/resources/
  application.yaml          # main config
  templates/index.html      # Thymeleaf home page
  static/, public/error/    # assets and error pages
src/test/
  java/com/javaparams/      # JavaParamsAPITest, ParameterRepoTest
  resources/                # test application.yaml, schema.sql, data.sql (seed: 10 parameters)
doc/                        # developer guide (README.md, flows.md)
```

## Domain model

- **`Parameter`** (`jp_parameter` table): `id`, `name` (e.g. `-Xmx`), `description`, `totalLikes`. Assigned IDs (no generation strategy).
- **`Vote`** (`jp_vote` table): tracks one vote per `(parameterId, username)` so a user can like a parameter only once. Uses a DB sequence (`seq_jp_vote`) for its ID.

## API endpoints

- `GET  /api/parameter/find`   — first 100 parameters
- `GET  /api/parameter/top`    — top 12 by likes
- `GET  /api/parameter/likes`  — parameters with likes > 0
- `POST /api/parameter/{id}/like` — toggle the authenticated user's like (adds a `Vote` and increments, or removes it and decrements)

All `/api/parameter/**` routes require authentication. Liking reads the GitHub `login` attribute from the `OAuth2AuthenticationToken`; requests without authentication return `401`.

Public/unauthenticated paths: `/`, `/login`, `/css/**`, `/js/**`, `/webjars/**`, `/actuator/**`. See `config/WebSecurityConfig.java`. CSRF is disabled for `/api/parameter/**`.

## Build, run, and test

```bash
# Run tests
./mvnw test

# Build the jar
./mvnw clean package        # produces target/javaparams.jar

# Run the app (defaults to port 8080)
./mvnw spring-boot:run
```

### Required environment variables

GitHub OAuth2 login needs credentials — set these before running:

```bash
export GITHUB_CLIENT_ID=...
export GITHUB_CLIENT_SECRET=...
```

Tests reference the same variables (`src/test/resources/application.yaml`); export them (dummy values are fine) if a test run complains.

### Databases

- **Prod/dev:** file-based H2 at `jdbc:h2:file:./javaparams` (`ddl-auto: none` — schema is not auto-created by Hibernate).
- **Tests:** in-memory H2 (`jdbc:h2:mem:javaparams-test`), seeded from `src/test/resources/schema.sql` + `data.sql` (10 JVM parameters). `ParameterRepoTest` asserts a count of 10 — update it if you change the seed data.

## Production deployment

- Runs at **https://javaparams.boaglio.com**, on the same server as the blog boaglio.com and other apps, as its own
  `systemd` service on `127.0.0.1:8086` behind **Apache** with a **Let's Encrypt** certificate. Never install nginx there.
- The **`prod`** Spring profile (`src/main/resources/application-prod.yaml`) sets quiet logging, Thymeleaf cache, lazy
  init, loopback bind, only `/actuator/health` (without details), and `forward-headers-strategy: framework` so
  OAuth redirects use the public HTTPS URL.
- Data is one JSON file, `/opt/javaparams/data/javaparams-db.json`, seeded from `db/catalog.json` only when it does
  not exist, so likes survive restarts and deploys.
- The scripts are in **`deploy/`**, see [`deploy/DEPLOY.md`](deploy/DEPLOY.md): `setup-server.sh` once on the server,
  then `deploy/deploy.sh`, also on the server, for each update (pull, build, restart, back to the previous jar on
  failure). The scripts run on the server and never use ssh.

## Useful URLs (when running locally)

- App home: http://localhost:8080/
- Actuator: http://localhost:8080/actuator (health, info, mappings)

## Conventions & notes for agents

- Use the Maven wrapper (`./mvnw` / `mvnw.cmd`), not a globally installed `mvn`.
- Prefer **constructor injection** (as existing classes do); avoid field `@Autowired` in production code.
- REST controllers live in `api/`; page controllers in `controller/`. Keep that split.
- Data access goes through Spring Data repositories in `repo/` — extend derived query methods rather than writing manual JDBC/JPQL where a method name suffices.
- Some comments and identifiers are in **Portuguese** (e.g. "Segurança", "Gerador de senha"). This is expected; match the surrounding language when editing a file.
- `WebSecurityConfig` and `SecurityConfigProperties` contain a `main`/password-encoder helper and an in-memory demo user. Do not commit real secrets.
- When changing entity fields, keep `schema.sql` (test) in sync, since Hibernate does not auto-DDL.
- Run `./mvnw test` before finishing a change.
