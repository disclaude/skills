package example.acme.shop.api;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

import java.time.Clock;
import java.time.Duration;
import java.time.Instant;

/** Whether everything works, for the check from outside. */
public final class Health {

    private static final Logger LOG = LoggerFactory.getLogger(Health.class);
    // The route is open to everyone, so many calls must not become many queries.
    private static final Duration VALIDITY = Duration.ofSeconds(10);

    private final Runnable _database;
    private final Clock _clock;
    private Instant _validUntil = Instant.MIN;
    private Answer _answer = Answer.ok("ok");

    /** The check of the database throws if there is no answer in time. */
    public Health(final Runnable database, final Clock clock) {
        _database = database;
        _clock = clock;
    }

    /** Synchronized, so that calls at the same time share one result. */
    synchronized Answer check() {
        final var now = _clock.instant();
        if (!now.isBefore(_validUntil)) {
            _answer = examine();
            _validUntil = now.plus(VALIDITY);
        }
        return _answer;
    }

    private Answer examine() {
        try {
            _database.run();
            return Answer.ok("ok");
        } catch (final RuntimeException failure) {
            LOG.error("health check failed", failure);
            return Answers.of(503);
        }
    }
}
