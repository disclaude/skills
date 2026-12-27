package example.acme.shop.database;

import org.postgresql.util.PSQLException;

import java.sql.SQLTransientConnectionException;
import java.util.Optional;

/** Reads the reason out of a failure, without showing the database library to the caller. */
public final class DatabaseFailures {

    private static final String QUERY_CANCELED = "57014";

    private DatabaseFailures() {
    }

    public static Optional<String> violatedConstraint(final Throwable failure) {
        return cause(failure, PSQLException.class)
                .flatMap(cause -> Optional.ofNullable(cause.getServerErrorMessage()))
                .flatMap(message -> Optional.ofNullable(message.getConstraint()));
    }

    /** A statement over its limit, or no free connection in time. */
    public static boolean isTimeout(final Throwable failure) {
        final var state = cause(failure, PSQLException.class).map(PSQLException::getSQLState);
        return state.filter(QUERY_CANCELED::equals).isPresent()
                || cause(failure, SQLTransientConnectionException.class).isPresent();
    }

    private static <T extends Throwable> Optional<T> cause(final Throwable failure, final Class<T> type) {
        for (Throwable current = failure; current != null; current = current.getCause()) {
            if (type.isInstance(current)) {
                return Optional.of(type.cast(current));
            }
        }
        return Optional.empty();
    }
}
