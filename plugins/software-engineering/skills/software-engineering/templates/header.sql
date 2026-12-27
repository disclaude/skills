-- Belongs into a migration that runs before the first table with a header.
CREATE SCHEMA IF NOT EXISTS audit;

-- Keeps the five header columns of a table that more than one person may change.
CREATE FUNCTION audit.keep_header() RETURNS trigger LANGUAGE plpgsql AS $$
DECLARE
    -- Set per transaction: SELECT set_config('shop.actor', 'customer:4711', true)
    actor text := nullif(current_setting('shop.actor', true), '');
BEGIN
    IF actor IS NULL THEN
        RAISE EXCEPTION 'write to %.% without an actor', TG_TABLE_SCHEMA, TG_TABLE_NAME;
    END IF;
    IF TG_OP = 'INSERT' THEN
        NEW.created_at := now();
        NEW.created_by := actor;
        NEW.row_version := 1;
    ELSE
        NEW.created_at := OLD.created_at;
        NEW.created_by := OLD.created_by;
        NEW.row_version := OLD.row_version + 1;
    END IF;
    NEW.updated_at := now();
    NEW.updated_by := actor;
    RETURN NEW;
END;
$$;

-- One such trigger per table with a header:
-- CREATE TRIGGER keep_header BEFORE INSERT OR UPDATE ON sales.order_item
--     FOR EACH ROW EXECUTE FUNCTION audit.keep_header();
