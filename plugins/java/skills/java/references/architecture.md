# Architekturpruefung

| Was | Womit |
|---|---|
| Vorgang, Repository und Fachregel eines anderen Pakets | Compiler: ohne `public` |
| Jeder Ausgang hat einen Status, jeder Enum-Wert eine Uebersetzung | Compiler: `switch` ohne `default` |
| Importe, Aufrufe, Kreise, `final` an Klassen, Namen | ArchUnit |
| `final` an Parametern und Variablen | Checkstyle |

Java hat keinen Linter fuer Importe wie Go. ArchUnit uebernimmt diese Rolle und gilt deshalb ab der ersten Klasse. Erst
ab dem zweiten Fachgebiet brauchst du die Pruefung auf Kreise, auf fremde Tabellen und die auf Vorgaenge und `…Lookup`
im Eingang, denn vorher ist beides nicht `public`.

Nimm [`ArchitectureTest`](../templates/src/test/java/example/acme/shop/ArchitectureTest.java) und
[`checkstyle.xml`](../templates/checkstyle.xml). Eine Regel sieht so aus:

```java
    @Test
    void aRowEndsInItsRepository() {
        methods().that().areDeclaredInClassesThat().haveSimpleNameEndingWith("Repository")
                .and().areNotPrivate()
                .should().notHaveRawReturnType(resideInAPackage("org.jooq..").or(resideInAPackage(GENERATED)))
                .check(MAIN);
    }
```

- Diese Regel braucht es zusaetzlich zu der auf Importe. Mit `var` reicht ein Vorgang eine Zeile weiter, ohne dass
  ArchUnit bei ihm eine Abhaengigkeit sieht.
- `SCHEMAS` ordnet jedem Fachgebiet sein Schema zu. Nur dieses Paket darf dessen Klassen aus `generated` nutzen, so ist
  ein Join auf fremde Tabellen rot. Ein Schema, das dort fehlt, prueft niemand.
- Bekommt ein fremder Dienst einen Client, verbiete dessen Bibliothek ueberall ausser im Paket des Clients.

Immer dazu gehoert ein Test, der jede Route ohne Sitzung aufruft, siehe `security.md` in `software-engineering`:

```java
    private static final Set<String> OPEN = Set.of("GET /healthz", "GET /healthz/full");

    @Test
    void everyRouteAsksWhoYouAre() {
        final var endpoints = _shop.server().endpoints();

        assertThat(endpoints).hasSizeGreaterThan(3);
        for (final var endpoint : endpoints) {
```

Er erwartet 401, ausser fuer `OPEN`. `endpoints()` steht in
[`HttpServer`](../templates/src/main/java/example/acme/shop/api/HttpServer.java) und greift auf `_javalin.unsafe` zu,
denn einen oeffentlichen Weg zu den Routen hat Javalin nicht.

## Fallen

- Ein `switch` ueber ein Enum wird zu einer eigenen Klasse wie `OrderRepository$1`. Regeln auf den Namen treffen sie
  nicht, deshalb `haveNameNotMatching(".*Repository(\\$.*)?")` und `areNotAnonymousClasses()`.
- Eine Regel, die keine Klasse findet, scheitert von selbst. Schalte `failOnEmptyShould` nicht ab. Dass der Import
  Vorgaenge gefunden hat, prueft `findsTheOperations`.
- ArchUnit liest Bytecode und sieht keine Reihenfolge, keine Kommentare und keine lokalen Typen.
- Das Checkstyle, das `maven-checkstyle-plugin` mitbringt, ist zu alt fuer Java 25. Setz die Version als Abhaengigkeit
  des Plugins.
- `FinalParameters` prueft ohne Angabe von `tokens` weder `catch` noch die Variable einer `for`-Schleife.
