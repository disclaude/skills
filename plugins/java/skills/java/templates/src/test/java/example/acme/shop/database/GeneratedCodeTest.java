package example.acme.shop.database;

import org.jooq.codegen.GenerationTool;
import org.jooq.meta.jaxb.Jdbc;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.io.TempDir;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Duration;
import java.util.Map;
import java.util.TreeMap;

import static org.assertj.core.api.Assertions.assertThat;

final class GeneratedCodeTest {

    private static final Path GENERATED = Path.of("example/acme/shop/generated");

    @Test
    void matchesTheMigrations(@TempDir final Path fresh) throws Exception {
        try (var database = TestDatabase.create()) {
            final var settings = database.settings(Duration.ofMinutes(1));
            final var configuration = GenerationTool.load(Files.newInputStream(Path.of("jooq-codegen.xml")))
                    .withJdbc(new Jdbc().withUrl(settings.url()).withUser(settings.user()));
            configuration.getGenerator().getTarget().setDirectory(fresh.toString());
            GenerationTool.generate(configuration);
        }

        final var expected = sources(fresh.resolve(GENERATED));

        assertThat(expected).isNotEmpty();
        assertThat(sources(Path.of("src/main/java").resolve(GENERATED)))
                .as("run mvn -P jooq generate-sources")
                .isEqualTo(expected);
    }

    private static Map<String, String> sources(final Path directory) throws IOException {
        final var found = new TreeMap<String, String>();
        try (var files = Files.walk(directory)) {
            for (final var file : files.filter(Files::isRegularFile).toList()) {
                found.put(directory.relativize(file).toString(), Files.readString(file));
            }
        }
        return found;
    }
}
