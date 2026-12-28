package example.acme.shop.api;

import example.acme.shop.TestClock;
import org.junit.jupiter.api.AutoClose;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;

import java.io.IOException;
import java.net.Socket;
import java.nio.charset.StandardCharsets;

import static org.assertj.core.api.Assertions.assertThat;

final class HttpServerTest {

    @AutoClose
    private final HttpServer _server = new HttpServer("1.8.0", new Health(() -> { }, new TestClock()));

    @ParameterizedTest
    @CsvSource({
            "200, GET /healthz, Accept: */*",
            "400, GET /%zz, Accept: */*",
            "403, POST /healthz, Origin: https://evil.example",
            "404, GET /nowhere, Accept: */*",
            "405, DELETE /healthz, Accept: */*",
            "431, GET /healthz, X-Long: "
    })
    void everyAnswerNamesTheVersion(
            final int status,
            final String target,
            final String header
    ) throws IOException {
        _server.start(0);
        final var value = status == 431 ? header + "a".repeat(10_000) : header;

        assertThat(raw(target + " HTTP/1.1\r\nHost: localhost\r\nConnection: close\r\n" + value + "\r\n\r\n"))
                .startsWith("HTTP/1.1 " + status + " ")
                .containsOnlyOnce("\r\nApp-Version: 1.8.0\r\n");
    }

    /** Sends the text as it is, because the client of the JDK refuses a broken address itself. */
    private String raw(final String request) throws IOException {
        try (var socket = new Socket("localhost", _server.port())) {
            socket.getOutputStream().write(request.getBytes(StandardCharsets.US_ASCII));
            return new String(socket.getInputStream().readAllBytes(), StandardCharsets.UTF_8);
        }
    }
}
