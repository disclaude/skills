package example.acme.shop.database;

import example.acme.shop.Secret;
import org.flywaydb.core.api.MigrationVersion;
import org.jooq.CloseableDSLContext;
import org.jooq.impl.DSL;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;
import java.time.Duration;
import java.util.HexFormat;

/** Gives a test its own migrated database, cloned from a template that is built once per set of migrations. */
public final class TestDatabase implements AutoCloseable {

    private static final Path MIGRATIONS = Path.of("src/main/resources/database/migration");
    private static final String USER = "shop";
    // The project belongs into the prefix, because several may share the server.
    private static final String PREFIX = "shop_template_";
    private static final String TEMPLATE = prepare();

    private final String _name;

    private TestDatabase(final String name) {
        _name = name;
    }

    public static TestDatabase create() {
        final var name = randomName();
        onServer("CREATE DATABASE " + name + " TEMPLATE " + TEMPLATE);
        return new TestDatabase(name);
    }

    /** An empty database that stopped at a migration, to test the one after it. */
    static TestDatabase createAt(final String version) {
        final var name = randomName();
        onServer("CREATE DATABASE " + name);
        final var database = new TestDatabase(name);
        database.migrateTo(version);
        return database;
    }

    void migrateTo(final String version) {
        Database.migrate(settings(Duration.ofMinutes(1)), MigrationVersion.fromVersion(version));
    }

    public DatabaseSettings settings(final Duration statementTimeout) {
        return settingsOf(_name, statementTimeout);
    }

    /** A connection next to the application, to prepare and check what is stored. */
    public CloseableDSLContext connect() {
        return connect(_name);
    }

    @Override
    public void close() {
        onServer("DROP DATABASE " + _name + " WITH (FORCE)");
    }

    private static String randomName() {
        final var random = new byte[8];
        new SecureRandom().nextBytes(random);
        return "shop_test_" + HexFormat.of().formatHex(random);
    }

    private static String prepare() {
        final var name = PREFIX + hashOfMigrations();
        try (var server = connect("postgres")) {
            // Builds of several checkouts may share the server; the lock ends with the connection.
            server.execute("SELECT pg_advisory_lock(hashtext('acme/shop template'))");
            final var finished = server.fetch("SELECT FROM pg_database WHERE datname = ? AND datistemplate", name);
            if (finished.isEmpty()) {
                build(server, name);
            }
        }
        return name;
    }

    private static void build(final CloseableDSLContext server, final String name) {
        // Only an own build cut short: a finished template with another hash belongs to another checkout.
        server.execute("DROP DATABASE IF EXISTS " + name + " WITH (FORCE)");
        server.execute("CREATE DATABASE " + name);
        Database.migrate(settingsOf(name, Duration.ofMinutes(1)));
        // Marked last, so a build cut short shows; a clone fails while a session is open on its template.
        server.execute("ALTER DATABASE " + name + " WITH IS_TEMPLATE true ALLOW_CONNECTIONS false");
    }

    private static String hashOfMigrations() {
        try (var files = Files.list(MIGRATIONS)) {
            final var hash = MessageDigest.getInstance("SHA-256");
            for (final var file : files.sorted().toList()) {
                hash.update(file.getFileName().toString().getBytes());
                hash.update(Files.readAllBytes(file));
            }
            return HexFormat.of().formatHex(hash.digest()).substring(0, 16);
        } catch (final IOException | NoSuchAlgorithmException failure) {
            throw new IllegalStateException("cannot read " + MIGRATIONS, failure);
        }
    }

    private static DatabaseSettings settingsOf(final String database, final Duration statementTimeout) {
        // Three connections: tests run in parallel, and the server allows 100 in total.
        return new DatabaseSettings(
                urlOf(database),
                USER,
                new Secret(""),
                3,
                statementTimeout
        );
    }

    private static void onServer(final String statement) {
        try (var server = connect("postgres")) {
            server.execute(statement);
        }
    }

    private static CloseableDSLContext connect(final String database) {
        return DSL.using(
                urlOf(database),
                USER,
                ""
        );
    }

    private static String urlOf(final String database) {
        final var server = System.getenv("TEST_DATABASE_SERVER");
        if (server == null) {
            throw new IllegalStateException("TEST_DATABASE_SERVER is missing, for example db:5432");
        }
        return "jdbc:postgresql://" + server + "/" + database;
    }
}
