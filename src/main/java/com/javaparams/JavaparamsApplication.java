package com.javaparams;

import java.util.ArrayList;
import java.util.List;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.context.annotation.ComponentScan;

@SpringBootApplication
@ComponentScan(basePackages = "com.javaparams")
public class JavaparamsApplication {

    /**
     * Environment variables the app cannot run correctly without. These back the
     * GitHub OAuth login (which is always enabled), and Spring would otherwise
     * leave the unresolved {@code ${...}} placeholders as literal text and boot
     * into a silently broken state. All other placeholders in the config have
     * sensible defaults, so they are optional.
     */
    private static final List<String> REQUIRED_ENV_VARS = List.of(
            "GITHUB_CLIENT_ID",
            "GITHUB_CLIENT_SECRET"
    );

    public static void main(String[] args) {
        requireEnvVars();
        SpringApplication.run(JavaparamsApplication.class, args);
    }

    /**
     * Fail fast (and shut down) if any required environment variable is missing
     * or blank, before Spring starts touching the database or the HTTP port.
     */
    private static void requireEnvVars() {
        // Spring's AOT/native build runs main() at build time (spring.aot.processing);
        // the real credentials are only needed when the app actually serves traffic.
        if (Boolean.getBoolean("spring.aot.processing")) {
            return;
        }
        List<String> missing = new ArrayList<>();
        for (String name : REQUIRED_ENV_VARS) {
            String value = System.getenv(name);
            if (value == null || value.isBlank()) {
                missing.add(name);
            }
        }
        if (!missing.isEmpty()) {
            System.err.println("""
                    FATAL: cannot start Javaparams — missing required environment variable(s): %s
                    Set them and try again, e.g.:
                      export GITHUB_CLIENT_ID=...
                      export GITHUB_CLIENT_SECRET=...""".formatted(String.join(", ", missing)));
            System.exit(1);
        }
    }

}
