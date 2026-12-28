package example.acme.shop.api;

import example.acme.shop.database.DatabaseFailures;
import io.javalin.http.HttpResponseException;

/** The only place that knows a status. A new outcome does not compile until it has one. */
final class Answers {

    private Answers() {
    }

    static Answer of(final Exception failure, final String requestId) {
        return switch (failure) {
            case InvalidInput invalid -> Answer.invalid(invalid.problems());
            case HttpResponseException known -> of(known.getStatus());
            case Exception slow when DatabaseFailures.isTimeout(slow) ->
                    Answer.refused(503, "Das hat zu lange gedauert. Bitte versuch es noch einmal.");
            default -> Answer.refused(500, "Etwas ist schiefgelaufen. Kennung: " + requestId);
        };
    }

    /** For what Javalin or Jetty refuses by itself, and for Health. */
    static Answer of(final int status) {
        return Answer.refused(status, switch (status) {
            case 400 -> "Die Anfrage ist nicht lesbar.";
            case 401 -> "Bitte melde dich an.";
            case 403 -> "Diese Anfrage kam von einer anderen Seite.";
            case 404 -> "Diese Adresse gibt es nicht.";
            case 405 -> "Das geht an dieser Adresse nicht.";
            case 413 -> "Die Anfrage ist zu groß.";
            case 414 -> "Die Adresse ist zu lang.";
            case 431 -> "Die Kopfzeilen der Anfrage sind zu lang.";
            case 503 -> "Der Dienst ist gerade gestört.";
            default -> "Die Anfrage ist nicht möglich.";
        });
    }
}
