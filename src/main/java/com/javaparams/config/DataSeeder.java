package com.javaparams.config;

import com.javaparams.domain.Parameter;
import com.javaparams.repo.ParameterRepository;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.boot.CommandLineRunner;
import org.springframework.context.annotation.Profile;
import org.springframework.stereotype.Component;

import java.util.List;

/**
 * Seeds the JVM parameter catalog on first run only.
 * <p>
 * Runs under the {@code prod} profile against the persistent H2 file. If the
 * catalog is already present (count &gt; 0) it does nothing, so accumulated
 * likes and votes are preserved across restarts.
 */
@Component
@Profile("prod")
public class DataSeeder implements CommandLineRunner {

    private static final Logger log = LoggerFactory.getLogger(DataSeeder.class);

    private final ParameterRepository parameterRepository;

    public DataSeeder(ParameterRepository parameterRepository) {
        this.parameterRepository = parameterRepository;
    }

    @Override
    public void run(String... args) {
        if (parameterRepository.count() > 0) {
            log.info("Parameter catalog already present ({} rows) — skipping seed.",
                    parameterRepository.count());
            return;
        }

        var catalog = List.of(
                new Parameter(1L, "-Xmx", "Sets the maximum heap size for the JVM."),
                new Parameter(2L, "-Xms", "Sets the minimum and the initial size (in bytes) of the heap."),
                new Parameter(3L, "-XX:+UseG1GC", "Enables the G1 garbage collector."),
                new Parameter(4L, "-XX:+UseParallelGC", "Enables the parallel garbage collector."),
                new Parameter(5L, "-XX:MaxPermSize", "Sets the maximum size of the permanent generation."),
                new Parameter(6L, "-XX:+PrintGCDetails", "Prints detailed information about each garbage collection."),
                new Parameter(7L, "-XX:+HeapDumpOnOutOfMemoryError", "Generates a heap dump when an OutOfMemoryError occurs."),
                new Parameter(8L, "-Dfile.encoding=UTF-8", "Sets the default file encoding to UTF-8."),
                new Parameter(9L, "-Duser.timezone=UTC", "Sets the JVM default timezone to UTC."),
                new Parameter(10L, "-XX:NewRatio", "Sets the ratio between young and old generation sizes.")
        );

        parameterRepository.saveAll(catalog);
        log.info("Seeded {} JVM parameters into an empty database.", catalog.size());
    }
}
