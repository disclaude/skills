package example.acme.shop.database;

import com.zaxxer.hikari.HikariConfig;
import com.zaxxer.hikari.HikariDataSource;
import org.flywaydb.core.Flyway;
import org.flywaydb.core.api.MigrationVersion;
import org.jooq.DSLContext;
import org.jooq.SQLDialect;
import org.jooq.impl.DSL;

import java.sql.DriverManager;
import java.sql.SQLException;
import java.util.Properties;
import java.util.function.Supplier;

/** Only repositories see it. Which transaction is open belongs to the thread, not to a parameter. */
public final class Database implements AutoCloseable {

    private final ScopedValue<DSLContext> _open = ScopedValue.newInstance();
    private final HikariDataSource _pool;
    private final DSLContext _dsl;

    public Database(final DatabaseSettings settings) {
        final var config = new HikariConfig();
        config.setJdbcUrl(settings.url());
        config.setUsername(settings.user());
        config.setPassword(settings.password().value());
        config.setMaximumPoolSize(settings.connections());
        config.setConnectionTimeout(settings.statementTimeout().toMillis());
        // Read-only until a transaction says otherwise, so a write next to it fails in the database.
        config.addDataSourceProperty(
                "options",
                "-c default_transaction_read_only=on -c statement_timeout=" + settings.statementTimeout().toMillis()
        );
        // The detail of a violated constraint quotes the row, and errors end up in the log.
        config.addDataSourceProperty("logServerErrorDetail", "false");
        _pool = new HikariDataSource(config);
        _dsl = DSL.using(_pool, SQLDialect.POSTGRES);
    }

    /** Brings the schema to the newest migration; main calls it before the first Database. */
    public static void migrate(final DatabaseSettings settings) {
        migrate(settings, MigrationVersion.LATEST);
    }

    /** Stops at a version. Only the test of a single migration needs it. */
    static void migrate(final DatabaseSettings settings, final MigrationVersion target) {
        Flyway.configure()
                .dataSource(
                        settings.url(),
                        settings.user(),
                        settings.password().value()
                )
                .locations("classpath:database/migration")
                // Otherwise the history table ends up in public.
                .defaultSchema("migration")
                .target(target)
                .load()
                .migrate();
    }

    /**
     * Throws if the server does not let a new connection in within two seconds.
     * Not from the pool, which takes five to give up on a server that hangs.
     */
    public static void check(final DatabaseSettings settings) {
        final var properties = new Properties();
        properties.setProperty("user", settings.user());
        properties.setProperty("password", settings.password().value());
        properties.setProperty("loginTimeout", "2");
        try (var _ = DriverManager.getConnection(settings.url(), properties)) {
            // The login is the answer.
        } catch (final SQLException failure) {
            throw new IllegalStateException("the database does not answer", failure);
        }
    }

    /** Sees the changes of the open transaction, if there is one. */
    public DSLContext read() {
        return _open.orElse(_dsl);
    }

    public DSLContext write() {
        return _open.orElseThrow(() -> new IllegalStateException("write outside of a transaction"));
    }

    <T> T inTransaction(final Actor actor, final Supplier<T> work) {
        if (_open.isBound()) {
            return work.get();
        }
        return _dsl.transactionResult(transaction -> {
            final var dsl = transaction.dsl();
            dsl.execute("SET TRANSACTION READ WRITE");
            // true ends the setting with the transaction, so the pool carries no actor into the next one.
            dsl.execute("SELECT set_config('shop.actor', ?, true)", actor.text());
            return ScopedValue.where(_open, dsl).call(work::get);
        });
    }

    @Override
    public void close() {
        _pool.close();
    }
}
