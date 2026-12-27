package example.acme.shop.database;

import java.util.function.Supplier;

/** What an operation gets instead of the database: it can group writes, but not run SQL. */
public final class Transactions {

    private final Database _database;

    public Transactions(final Database database) {
        _database = database;
    }

    /** Joins the open transaction, whose actor then counts. Only an exception rolls back, not a returned refusal. */
    public <T> T run(final Actor actor, final Supplier<T> work) {
        return _database.inTransaction(actor, work);
    }
}
