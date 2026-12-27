package example.acme.shop;

import java.time.Instant;
import java.util.UUID;

/** The header of a row that more than one person may change. A trigger keeps it, a repository reads it. */
public record Versioned(
        UUID id,
        long version,
        Instant createdAt,
        Instant updatedAt,
        String createdBy,
        String updatedBy
) {
}
