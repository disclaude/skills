package example.acme.shop;

import example.acme.shop.database.TestDatabase;
import org.junit.jupiter.api.Test;

import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse.BodyHandlers;
import java.nio.file.Path;
import java.time.Duration;
import java.util.Map;

import static org.assertj.core.api.Assertions.assertThat;

final class ApplicationTest {

    @Test
    void theFirstLineNamesVersionAndCommit() throws Exception {
        assertThat(firstLine(Map.of("APP_VERSION", "1.8.0", "APP_COMMIT", "6a43207")))
                .contains("\"msg\":\"starting\"", "\"version\":\"1.8.0\"", "\"commit\":\"6a43207\"");
    }

    /** Docker sets an empty variable if the build passes no version. */
    @Test
    void withoutAnImageBothAreDev() throws Exception {
        assertThat(firstLine(Map.of("APP_VERSION", "")))
                .contains("\"msg\":\"starting\"", "\"version\":\"dev\"", "\"commit\":\"dev\"");
    }

    @Test
    void aLostDatabaseShowsOnlyInTheFullCheck() throws Exception {
        final var database = TestDatabase.create();
        final var settings = new Settings(
                database.settings(Duration.ofSeconds(1)),
                0,
                "1.8.0",
                "6a43207"
        );
        try (var application = new Application(settings)) {
            database.close();

            assertThat(statusOf(application, "/healthz")).isEqualTo(200);
            assertThat(statusOf(application, "/healthz/full")).isEqualTo(503);
        }
    }

    private static int statusOf(final Application application, final String path) throws Exception {
        final var address = URI.create("http://localhost:" + application.server().port() + path);
        try (var client = HttpClient.newHttpClient()) {
            return client.send(HttpRequest.newBuilder(address).build(), BodyHandlers.discarding()).statusCode();
        }
    }

    /** As a process, because only that has an environment of its own. Nothing listens at the port, so it ends. */
    private static String firstLine(final Map<String, String> image) throws IOException {
        final var builder = new ProcessBuilder(
                Path.of(System.getProperty("java.home"), "bin", "java").toString(),
                "-cp",
                System.getProperty("java.class.path"),
                "example.acme.shop.Application"
        ).redirectError(ProcessBuilder.Redirect.DISCARD);
        builder.environment().clear();
        builder.environment().putAll(Map.of(
                "DATABASE_URL", "jdbc:postgresql://localhost:1/shop",
                "DATABASE_USER", "shop",
                "DATABASE_PASSWORD", "unused",
                "HTTP_PORT", "0"
        ));
        builder.environment().putAll(image);
        return builder.start().inputReader().readAllAsString().lines().findFirst().orElseThrow();
    }
}
