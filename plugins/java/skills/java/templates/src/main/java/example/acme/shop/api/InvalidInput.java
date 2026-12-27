package example.acme.shop.api;

import org.eclipse.collections.api.factory.Lists;
import org.eclipse.collections.api.list.ImmutableList;

import java.util.Optional;

final class InvalidInput extends RuntimeException {

    private final ImmutableList<Answer.Problem> _problems;

    InvalidInput(final ImmutableList<Answer.Problem> problems) {
        super(problems.size() + " invalid fields");
        _problems = problems;
    }

    InvalidInput(final String field, final String message) {
        this(Lists.immutable.of(new Answer.Problem(Optional.of(field), message)));
    }

    static InvalidInput unreadable() {
        final var problem = new Answer.Problem(Optional.empty(), "Die Anfrage ist nicht lesbar.");
        return new InvalidInput(Lists.immutable.of(problem));
    }

    ImmutableList<Answer.Problem> problems() {
        return _problems;
    }
}
