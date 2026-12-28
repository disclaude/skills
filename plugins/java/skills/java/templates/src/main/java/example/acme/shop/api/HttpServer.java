package example.acme.shop.api;

import io.javalin.Javalin;
import io.javalin.config.JavalinConfig;
import io.javalin.config.RoutesConfig;
import io.javalin.http.Context;
import io.javalin.http.ForbiddenResponse;
import io.javalin.http.Handler;
import io.javalin.http.HttpResponseException;
import io.javalin.router.Endpoint;
import org.eclipse.collections.api.factory.Lists;
import org.eclipse.collections.api.list.ImmutableList;
import org.eclipse.jetty.http.HttpHeader;
import org.eclipse.jetty.io.Content;
import org.eclipse.jetty.server.Request;
import org.eclipse.jetty.server.Response;
import org.eclipse.jetty.util.Callback;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.slf4j.MDC;

import java.security.SecureRandom;
import java.time.Duration;
import java.util.HexFormat;
import java.util.Set;

public final class HttpServer implements AutoCloseable {

    private static final Logger LOG = LoggerFactory.getLogger(HttpServer.class);
    private static final SecureRandom RANDOM = new SecureRandom();
    private static final String REQUEST_ID = "request_id";
    private static final String VERSION = "App-Version";
    private static final Set<String> READING = Set.of("GET", "HEAD", "OPTIONS");
    private static final long LARGEST_REQUEST = 1024 * 1024;
    // Longer than the limit of a statement, so that a request in flight ends by itself.
    private static final Duration LONGEST_STOP = Duration.ofSeconds(20);

    private final String _version;
    private final Health _health;
    private final Javalin _javalin;

    public HttpServer(final String version, final Health health) {
        _version = version;
        _health = health;
        _javalin = Javalin.create(this::configure);
    }

    @FunctionalInterface
    interface OpenHandler {
        Answer answer(Context context);
    }

    public void start(final int port) {
        _javalin.start(port);
    }

    public int port() {
        return _javalin.port();
    }

    /** Every route, so that a test can call each one without a session. */
    public ImmutableList<Endpoint> endpoints() {
        return Lists.immutable.ofAll(_javalin.unsafe.internalRouter.allHttpHandlers())
                .collect(handler -> handler.endpoint)
                .select(endpoint -> endpoint.method.isHttpMethod());
    }

    @Override
    public void close() {
        _javalin.stop();
    }

    private void configure(final JavalinConfig config) {
        config.startup.showJavalinBanner = false;
        config.http.maxRequestSize = LARGEST_REQUEST;
        // Otherwise a wrong method answers 404.
        config.http.prefer405over404 = true;
        // Otherwise stop cuts off the requests in flight, and Jetty answers what it cannot read as HTML.
        config.jetty.modifyServer(server -> {
            server.setStopTimeout(LONGEST_STOP.toMillis());
            server.setErrorHandler(this::refuseUnreadable);
        });
        config.jsonMapper(Json.forJavalin());
        config.requestLogger.http(HttpServer::logRequest);
        config.routes.before(context -> MDC.put(REQUEST_ID, HexFormat.of().formatHex(randomBytes())));
        // Before anything can refuse the request, so that every answer has it.
        config.routes.before(context -> context.header(VERSION, _version));
        config.routes.before(HttpServer::refuseOtherSites);
        config.routes.exception(Exception.class, HttpServer::refuse);
        // Javalin answers its own exceptions as plain text unless they are named here.
        config.routes.exception(HttpResponseException.class, HttpServer::refuse);
        routes(config.routes);
    }

    /** All routes. The adapter says who may use one. */
    private void routes(final RoutesConfig routes) {
        routes.get("/healthz", open(_ -> Answer.ok("ok")));
        routes.get("/healthz/full", open(_ -> _health.check()));
    }

    private static Handler open(final OpenHandler handler) {
        return context -> handler.answer(context).send(context);
    }

    /** Only a browser sends these headers. A token or a webhook has neither and brings no cookie. */
    private static void refuseOtherSites(final Context context) {
        if (!READING.contains(context.req().getMethod()) && !isOwnSite(context)) {
            throw new ForbiddenResponse();
        }
    }

    private static boolean isOwnSite(final Context context) {
        final var site = context.header("Sec-Fetch-Site");
        if (site != null) {
            return site.equals("same-origin") || site.equals("none");
        }
        final var origin = context.header("Origin");
        // Behind a proxy the scheme is not known here, so only the host counts.
        return origin == null || origin.replaceFirst("^https?://", "").equals(context.host());
    }

    private static byte[] randomBytes() {
        final var bytes = new byte[8];
        RANDOM.nextBytes(bytes);
        return bytes;
    }

    private static void refuse(final Exception failure, final Context context) {
        final var answer = Answers.of(failure, MDC.get(REQUEST_ID));
        if (answer.status() >= 500) {
            LOG.error("request failed", failure);
        }
        answer.send(context);
    }

    /** Jetty refuses a broken address or too long headers before any route sees the request. */
    private boolean refuseUnreadable(
            final Request request,
            final Response response,
            final Callback callback
    ) {
        final var answer = Answers.of(response.getStatus());
        LOG.atInfo().addKeyValue("status", answer.status()).log("unreadable request");
        response.getHeaders().put(HttpHeader.CONTENT_TYPE, "application/json");
        response.getHeaders().put(VERSION, _version);
        Content.Sink.write(
                response,
                true,
                Json.write(answer.body()),
                callback
        );
        return true;
    }

    private static void logRequest(final Context context, final Float milliseconds) {
        LOG.atInfo()
                .addKeyValue("method", context.method().name())
                .addKeyValue("path", context.path())
                .addKeyValue("status", context.statusCode())
                .addKeyValue("duration_ms", Math.round(milliseconds))
                .log("request");
        // The thread serves other requests next.
        MDC.remove(REQUEST_ID);
    }
}
