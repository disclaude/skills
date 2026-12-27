package example.acme.shop.database;

import example.acme.shop.Secret;

import java.time.Duration;

public record DatabaseSettings(
        String url,
        String user,
        Secret password,
        int connections,
        Duration statementTimeout
) {
}
