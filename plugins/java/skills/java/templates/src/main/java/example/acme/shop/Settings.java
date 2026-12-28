package example.acme.shop;

import com.github.zrdj.java.properties.ApplicationProperty;
import com.github.zrdj.java.properties.ApplicationPropertyStore;
import com.github.zrdj.java.properties.ApplicationPropertyValue;
import example.acme.shop.database.DatabaseSettings;
import org.eclipse.collections.api.factory.Lists;
import org.eclipse.collections.api.list.MutableList;

import java.time.Duration;
import java.util.Optional;

public record Settings(
        DatabaseSettings database,
        int port,
        String version,
        String commit
) {

    private static final int LARGEST_PORT = 65_535;
    // Only the image knows version and commit.
    private static final String LOCAL = "dev";

    private enum Key implements ApplicationProperty {
        DatabaseUrl("DATABASE_URL", false),
        DatabaseUser("DATABASE_USER", false),
        DatabasePassword("DATABASE_PASSWORD", true),
        HttpPort("HTTP_PORT", false),
        AppVersion("APP_VERSION", false),
        AppCommit("APP_COMMIT", false);

        private final String _name;
        private final boolean _secret;

        Key(final String name, final boolean secret) {
            _name = name;
            _secret = secret;
        }

        @Override
        public String key() {
            return _name;
        }

        @Override
        public boolean isSecret() {
            return _secret;
        }
    }

    /** Names every missing or invalid setting at once, never a value. */
    public static Settings read(final ApplicationPropertyStore store) {
        final var problems = Lists.mutable.<String>empty();
        final var url = text(store, Key.DatabaseUrl, problems);
        final var user = text(store, Key.DatabaseUser, problems);
        final var password = text(store, Key.DatabasePassword, problems);
        final var port = port(text(store, Key.HttpPort, problems), problems);
        if (problems.notEmpty()) {
            throw new IllegalStateException("settings: " + problems.makeString(", "));
        }
        return new Settings(
                new DatabaseSettings(
                        url,
                        user,
                        new Secret(password),
                        10,
                        // A free connection and a lock may each take this long. The browser gives up after eight.
                        Duration.ofSeconds(3)
                ),
                port,
                find(store, Key.AppVersion).orElse(LOCAL),
                find(store, Key.AppCommit).orElse(LOCAL)
        );
    }

    private static Optional<String> find(final ApplicationPropertyStore store, final Key key) {
        return store.get(key)
                .map(ApplicationPropertyValue::asString)
                .filter(found -> !found.isBlank());
    }

    private static String text(
            final ApplicationPropertyStore store,
            final Key key,
            final MutableList<String> problems
    ) {
        final var value = find(store, key);
        if (value.isEmpty()) {
            problems.add(key.key() + " is missing");
        }
        return value.orElse("");
    }

    private static int port(final String text, final MutableList<String> problems) {
        final var number = Optional.of(text)
                .filter(value -> value.matches("[0-9]{1,5}"))
                .map(Integer::parseInt)
                .filter(value -> value <= LARGEST_PORT);
        if (number.isEmpty() && !text.isEmpty()) {
            problems.add("HTTP_PORT is no port");
        }
        return number.orElse(0);
    }
}
