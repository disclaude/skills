package example.acme.shop.database;

import java.util.UUID;

/** Who caused a write; the trigger copies it into created_by and updated_by. */
public record Actor(String text) {

    public static final Actor SYSTEM = new Actor("system");

    public static Actor customer(final UUID id) {
        return new Actor("customer:" + id);
    }
}
