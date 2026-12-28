package example.acme.shop.database;

import example.acme.shop.Secret;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.Timeout;

import java.io.IOException;
import java.net.ServerSocket;
import java.time.Duration;

import static org.assertj.core.api.Assertions.assertThatThrownBy;

final class DatabaseCheckTest {

    /** Takes the connection and says nothing, like a database that hangs. */
    @Test
    @Timeout(value = 5, threadMode = Timeout.ThreadMode.SEPARATE_THREAD)
    void aSilentServerIsGoneAfterTwoSeconds() throws IOException {
        try (var silent = new ServerSocket(0)) {
            final var settings = new DatabaseSettings(
                    "jdbc:postgresql://localhost:" + silent.getLocalPort() + "/shop",
                    "shop",
                    new Secret(""),
                    1,
                    Duration.ofMinutes(1)
            );

            assertThatThrownBy(() -> Database.check(settings)).hasMessage("the database does not answer");
        }
    }
}
