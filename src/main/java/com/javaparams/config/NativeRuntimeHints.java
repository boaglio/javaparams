package com.javaparams.config;

import org.springframework.aot.hint.MemberCategory;
import org.springframework.aot.hint.RuntimeHints;
import org.springframework.aot.hint.RuntimeHintsRegistrar;
import org.springframework.context.annotation.Configuration;
import org.springframework.context.annotation.ImportRuntimeHints;

import com.javaparams.domain.Parameter;
import com.javaparams.domain.Vote;
import com.javaparams.repo.JsonDatabase;

/**
 * GraalVM native-image hints.
 * <p>
 * Spring AOT registers hints for the framework and for Spring-managed JSON
 * (the MVC {@code ObjectMapper}), but the {@link JsonDatabase} uses its own
 * hand-rolled Jackson {@code JsonMapper} to read/write the database file. The
 * types it binds — and the seed resource it reads from the classpath — are not
 * discoverable by AOT, so we register them explicitly here.
 */
@Configuration(proxyBeanMethods = false)
@ImportRuntimeHints(NativeRuntimeHints.Hints.class)
public class NativeRuntimeHints {

    static class Hints implements RuntimeHintsRegistrar {

        @Override
        public void registerHints(RuntimeHints hints, ClassLoader classLoader) {
            for (Class<?> type : new Class<?>[]{Parameter.class, Vote.class, JsonDatabase.DbData.class}) {
                hints.reflection().registerType(type,
                        MemberCategory.INVOKE_DECLARED_CONSTRUCTORS,
                        MemberCategory.INVOKE_PUBLIC_METHODS,
                        MemberCategory.DECLARED_FIELDS);
            }
            // Seed catalog read from the classpath on first run — must be embedded.
            hints.resources().registerPattern("db/catalog.json");
        }
    }
}
