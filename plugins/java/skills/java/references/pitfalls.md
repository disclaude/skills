# Fallen

## JSON

Die ersten fuenf Punkte loest [`Json`](../templates/src/main/java/example/acme/shop/api/Json.java).

- Ein fehlendes Feld wird `0` oder `null`, ohne Fehler. Nur `Optional` wird `Optional.empty()`, auch bei `null`.
  Deshalb ist jedes Feld einer Anfrage `Optional`.
- Aus `1.9` macht Jackson fuer `int` und `long` eine `1`. Schalte `ACCEPT_FLOAT_AS_INT` ab.
- Hinter dem ersten Wert liest Jackson nicht weiter: `{…} x` geht durch. Schalte `FAIL_ON_TRAILING_TOKENS` ein.
- `context.bodyAsClass` macht aus dem Inhalt `null` einen Fehler 500.
- `context.body()` wirft bei einem unbekannten Zeichensatz im `Content-Type`, etwa `charset=utf-99`. Ohne eigenes
  `catch` wird daraus 500 statt 400.
- Ohne `jdk8` und `jsr310` scheitern `Optional` und `Instant`, ohne `eclipse-collections` das Lesen einer
  `ImmutableList`. Bau keinen zweiten `ObjectMapper`.
- Traegt ein gelesener Typ `@JsonUnwrapped`, meldet Jackson unbekannte Felder nicht mehr: `{…, "foreign": 1}` geht
  durch. Nimm es nur in Antworten, nie in einer Anfrage.
- `@JsonUnwrapped Optional<Versioned>` schreibt Jackson flach, liest es aber nicht zurueck: `Unrecognized field "id"`.
- `UUID.fromString` nimmt auch `1-1-1-1-1`. Vergleich danach `id.toString().equalsIgnoreCase(text)`. Mit `equals`
  lehnst du gueltige Kennungen in Grossbuchstaben ab.

## HTTP

Die ersten drei Punkte loest [`HttpServer`](../templates/src/main/java/example/acme/shop/api/HttpServer.java).

- Eine kaputte Adresse (400) oder zu lange Kopfzeilen (431) beantwortet Jetty selbst, als HTML und ohne Zeile im Log.
  Erst `setErrorHandler` am Server aendert das.
- Eigene Exceptions von Javalin (404, 405, 413) erreichen den Handler fuer `Exception` nicht und antworten als reiner
  Text. Meld `HttpResponseException` eigens an.
- Ohne `prefer405over404` ergibt eine falsche Methode 404.
- `reflectClientOrigin` zusammen mit `allowCredentials` oeffnet die Schnittstelle fuer jede fremde Seite. Nenn die
  erlaubten Adressen einzeln.
- OkHttp begrenzt ohne Angabe nur Verbinden, einzelnes Lesen und Schreiben auf je zehn Sekunden, nie den ganzen Aufruf.
  Setz `callTimeout(…)`, es zaehlt von der Namensaufloesung bis zum letzten Byte der Antwort. Eine laufende
  Namensaufloesung bricht es aber nicht ab, der Fehler kommt erst danach.
- OkHttp wiederholt nach einem Fehler der Verbindung von selbst, auch `POST`. Darf ein Aufruf nicht doppelt laufen und
  hat er keinen Schluessel (`external-services` 5), setz `retryOnConnectionFailure(false)`.
- Lies die Antwort in `try (var response = …)`, sonst bleibt die Verbindung belegt. Halt je Anbieter einen Client, nicht
  je Aufruf einen: Er traegt den Vorrat an Verbindungen.

## Logging

- Der Treiber haengt das Detail von PostgreSQL an `getMessage()` der Exception. `logServerErrorDetail=false` an der
  Verbindung laesst es weg, wie in `Database`.
- Ein `record` gibt in `toString()` alle Felder aus, auch das Passwort. Geheimnisse bekommen den Typ
  [`Secret`](../templates/src/main/java/example/acme/shop/Secret.java).
- Felder gehen mit `LOG.atInfo().addKeyValue("status", 409).log("request")` ins JSON, nicht im Text. Sie erscheinen als
  Text, auch Zahlen.
- `MDC` haengt am Thread. Setz die Kennung vor der Anfrage und entfern sie nach der Zeile, sonst traegt sie die
  naechste.
- Ein Appender im Test gehoert an den Root-Logger. An einem einzelnen Logger schluckt er dessen Zeilen fuer alle.

## Konfiguration

Die Punkte loest [`Settings`](../templates/src/main/java/example/acme/shop/Settings.java), den letzten `log4j2.xml`.

- Version und Commit (`operations` 5) kommen im Image aus `APP_VERSION` und `APP_COMMIT`. Die Vorlage liest sie noch
  nicht, sie gehoeren in `Settings` und in die erste Zeile von `Application.main`. Danach setzt `HttpServer` die Version
  in einem `before` vor `refuseOtherSites` als Kopf `App-Version` (`interface` 14). Was Jetty selbst ablehnt, bekommt
  ihn in `refuseUnreadable`.
- `store.get(…)` mit `orElseThrow` meldet nur die erste fehlende Einstellung.
- `asInteger()` wird bei einem ungueltigen Wert leer und sieht aus wie fehlend.
- `isSecret()` verdeckt nur einen Teil: `java-properties` loggt auf `DEBUG` die ersten 20 % eines Geheimnisses.

## Start und Ende

[`Application`](../templates/src/main/java/example/acme/shop/Application.java) schliesst in einem einzigen
Shutdown-Hook erst den Server, dann die Datenbank und zuletzt das Log. Jobs gehoeren zwischen Server und Datenbank.

- Mehrere Hooks laufen gleichzeitig. Der von Log4j schneidet so die letzten Zeilen ab, deshalb `shutdownHook="disable"`.
  Liegt wie bei Javalin die Servlet-API im Klassenpfad, ist er ohnehin aus. Verlass dich nicht darauf.
- `stop()` bricht laufende Anfragen ab. Erst `setStopTimeout` am Server von Jetty laesst sie fertig werden.

## Build

- Bau immer mit `clean`, wenn sich eine Signatur geaendert hat. Der inkrementelle Compiler von Maven laesst sonst alte
  Aufrufer stehen, und der Fehler zeigt sich erst zur Laufzeit.
- Liefere das eigene JAR neben `lib/` aus, nie ein Fat JAR. Beim Zusammenlegen ueberschreiben sich gleichnamige Dateien
  wie `META-INF/services`, und erst der Start scheitert.

## Injection mit `jusecase-inject`

Gilt nur fuer Repos, die es schon nutzen.

- Ohne `@Component` bleiben `@Inject`-Felder `null`. Pruef mit ArchUnit, dass jede solche Klasse die Annotation hat und
  registriert ist.
- Felder werden beim `new` gefuellt. Was spaeter registriert wird, fehlt.
- `Injector.getInstance()` ist fuer die ganze JVM einer. Nur der Start darf ihn aufrufen, und Tests, die ihn teilen,
  laufen nicht parallel.
- `@Inject`-Felder koennen nicht `final` sein. Das ist die Ausnahme in `ground-rules.md` von `software-engineering`.
