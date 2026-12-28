package example.acme.shop;

import com.github.zrdj.java.properties.store.SystemEnvironmentStore;
import example.acme.shop.api.Health;
import example.acme.shop.api.HttpServer;
import example.acme.shop.database.Database;
import org.apache.logging.log4j.LogManager;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

import java.time.Clock;

/** Builds everything by hand, in the order of its dependencies. */
public final class Application implements AutoCloseable {

    private static final Logger LOG = LoggerFactory.getLogger(Application.class);

    private final Database _database;
    private final HttpServer _server;

    public Application(final Settings settings) {
        _database = new Database(settings.database());
        final var health = new Health(() -> Database.check(settings.database()), Clock.systemUTC());
        _server = new HttpServer(settings.version(), health);
        _server.start(settings.port());
    }

    static void main() {
        try {
            final var settings = Settings.read(new SystemEnvironmentStore(LoggerFactory::getLogger));
            LOG.atInfo()
                    .addKeyValue("version", settings.version())
                    .addKeyValue("commit", settings.commit())
                    .log("starting");
            Database.migrate(settings.database());
            LOG.info("database migrated");
            final var application = new Application(settings);
            // The only hook: several would run at the same time.
            Runtime.getRuntime().addShutdownHook(new Thread(() -> end(application), "shutdown"));
            LOG.info("started");
        } catch (final RuntimeException failure) {
            LOG.error("start failed", failure);
            LogManager.shutdown();
            System.exit(1);
        }
    }

    public HttpServer server() {
        return _server;
    }

    /** The server first, so that requests in flight still have a database. */
    @Override
    public void close() {
        try (_database) {
            _server.close();
        }
    }

    private static void end(final Application application) {
        try {
            application.close();
            LOG.info("stopped");
        } catch (final RuntimeException failure) {
            LOG.error("stop failed", failure);
        } finally {
            // Last, because log4j2.xml switches off the hook of Log4j.
            LogManager.shutdown();
        }
    }
}
