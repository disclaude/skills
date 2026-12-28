-- Belongs into a migration that runs after header.sql and before the first table with a header.
CREATE TABLE audit.deletion (
    id         uuid        PRIMARY KEY DEFAULT uuidv7(),
    table_name text        NOT NULL,
    row_id     uuid        NOT NULL,
    actor      text        NOT NULL,
    logged_at  timestamptz NOT NULL
);

-- Logs who deleted a row and when, never what it held. Also fires for rows that go by ON DELETE CASCADE.
CREATE FUNCTION audit.log_deletion() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
    -- Set per transaction: SELECT set_config('shop.actor', 'customer:4711', true)
    actor text := nullif(current_setting('shop.actor', true), '');
BEGIN
    IF actor IS NULL THEN
        RAISE EXCEPTION 'delete from %.% without an actor', TG_TABLE_SCHEMA, TG_TABLE_NAME;
    END IF;
    INSERT INTO audit.deletion (table_name, row_id, actor, logged_at)
    VALUES (TG_TABLE_SCHEMA || '.' || TG_TABLE_NAME, OLD.id, actor, now());
    RETURN NULL;
END;
$$;

-- One such trigger per table with a header:
-- CREATE TRIGGER log_deletion AFTER DELETE ON sales.order_item
--     FOR EACH ROW EXECUTE FUNCTION audit.log_deletion();
-- TRUNCATE does not fire it, the application never truncates.

-- A job keeps the log for one year, with the time from the clock of the application:
-- DELETE FROM audit.deletion WHERE logged_at < $1;
-- The log has no trigger of its own, so the job leaves no entries.
