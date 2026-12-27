package example.acme.shop.api;

import com.fasterxml.jackson.annotation.JsonInclude;
import com.fasterxml.jackson.annotation.JsonInclude.Include;
import io.javalin.http.Context;
import org.eclipse.collections.api.factory.Lists;
import org.eclipse.collections.api.list.ImmutableList;

import java.util.Optional;

record Answer(int status, Object body) {

    record Problem(Optional<String> field, String message) {
    }

    record Problems(
            ImmutableList<Problem> errors,
            @JsonInclude(Include.NON_ABSENT) Optional<String> code
    ) {
    }

    static Answer ok(final Object body) {
        return new Answer(200, body);
    }

    static Answer created(final Object body) {
        return new Answer(201, body);
    }

    static Answer refused(final int status, final String message) {
        return refused(
                status,
                message,
                Optional.empty()
        );
    }

    /** Only for a version that is out of date. Every other 409 is refused without a code. */
    static Answer versionConflict(final String message) {
        return refused(
                409,
                message,
                Optional.of("version_conflict")
        );
    }

    private static Answer refused(
            final int status,
            final String message,
            final Optional<String> code
    ) {
        return new Answer(status, new Problems(Lists.immutable.of(new Problem(Optional.empty(), message)), code));
    }

    static Answer invalid(final ImmutableList<Problem> problems) {
        return new Answer(400, new Problems(problems, Optional.empty()));
    }

    void send(final Context context) {
        context.status(status).json(body);
    }
}
