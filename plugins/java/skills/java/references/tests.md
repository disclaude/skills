# Tests

```java
final class CancelOrderTest {

    @AutoClose
    private final TestShop _shop = TestShop.start();
    private final UUID _customer = UUID.randomUUID();

    @Test
    void aShippedOrderStays() {
        final var order = _shop.shipped(_customer);

        final var reply = _shop.post(_customer, "/orders/" + order + "/cancel");

        assertThat(reply).isEqualTo(new TestShop.Reply(
                409,
                """
                {"errors":[{"field":null,"message":"Die Bestellung ist schon versandt."}]}"""
        ));
        assertThat(_shop.stored(order)).isEqualTo("shipped");
        assertThat(_shop.reserved(order)).isTrue();
    }
```

`TestShop` startet `Application` wie `main`, mit eigener Datenbank und Port 0, und ruft sie mit
`java.net.http.HttpClient` auf. `stored` und `reserved` lesen ueber eine eigene Verbindung, was gespeichert ist. JUnit
baut die Testklasse je Test neu, also hat jeder Test seine eigene Anwendung.

**1. Gib jedem Test eine eigene Datenbank, geklont aus einer migrierten Vorlage.** Nimm
[`TestDatabase`](../templates/src/test/java/example/acme/shop/database/TestDatabase.java).

- Die Vorlage heisst `shop_template_{hash der Migrationen}`. Ersetzt wird nur eine halb gebaute mit demselben Namen,
  denn eine andere kann einem anderen Checkout auf demselben Server gehoeren.
- Alte Vorlagen bleiben deshalb liegen, je Stand der Migrationen eine. Du erkennst sie am Anfang `shop_template_` und
  `datistemplate` in `pg_database`. Laeuft kein Test, darfst du alle loeschen, der naechste Lauf baut seine neu: erst
  `ALTER DATABASE … IS_TEMPLATE false`, dann `DROP DATABASE`.
- `IS_TEMPLATE true` kommt erst nach den Migrationen, so faellt ein abgebrochener Bau auf. `ALLOW_CONNECTIONS false`
  gehoert dazu, denn bei offener Verbindung scheitert der Klon.
- Halt den Pool im Test klein, dort sind es 3 Verbindungen. HikariCP oeffnet sonst je Test 10, und PostgreSQL erlaubt
  100.
- `DSL.using(url, …)` oeffnet eine Verbindung, die erst `close()` beendet. Nimm es nur mit `try (…)`.

**2. Nimm die PostgreSQL, die neben dem Entwicklungscontainer laeuft, kein `testcontainers`.** Das braeuchte den
Docker-Socket im Container und in der CI. `TEST_DATABASE_SERVER` nennt Adresse und Port, etwa `db:5432`.

**3. Lauf parallel und in zufaelliger Reihenfolge.** Das setzt
[`junit-platform.properties`](../templates/src/test/resources/junit-platform.properties). Deshalb gibt es im Code kein
veraenderliches `static`, auch keine Dienste in statischen Feldern.

**4. Uebergib die Uhr als `java.time.Clock` im Konstruktor.** `Instant.now()` ohne Uhr verbietet der Architekturtest.
`ApplicationTime.now()` oder eine andere statische Uhr ist dasselbe Problem unter anderem Namen.

**5. Ersetz einen fremden Dienst mit einem kleinen HTTP-Server im Test**, etwa `com.sun.net.httpserver.HttpServer` aus
dem JDK. So laufen auch Client, Zeitlimit und Lesen der Antwort mit.

**6. Nenn den Test nach dem Ausgang**, etwa `aShippedOrderStays`. Die Tests auf fremde Daten (`backend-layers` 5)
heissen etwa `aForeignOrderStays` und `theListShowsNoForeignOrder`. `@ParameterizedTest` nur, wenn alle Faelle gleich
ablaufen.

**7. Halt die Sperre im Test selbst, um Gleichzeitigkeit zu pruefen.** Ohne `.forUpdate()` in `lock` wird dieser Test
jedes Mal rot:

```java
    @Test
    void waitsForAShipmentInProgress() {
        final var order = _shop.placed(_customer);

        try (var shipping = _shop.connect()) {
            final var reply = shipping.transactionResult(transaction -> {
                // The update holds the lock until this transaction ends.
                _shop.ship(transaction.dsl(), order);
                final var cancelling = CompletableFuture.supplyAsync(
                        () -> _shop.post(_customer, "/orders/" + order + "/cancel")
                );
                _shop.awaitWaiting(1);
                return cancelling;
            }).join();

            assertThat(reply.status()).isEqualTo(409);
        }
        assertThat(_shop.stored(order)).isEqualTo("shipped");
    }
```

```java
// TestShop
    /** Returns once so many sessions of this database wait for a lock. */
    void awaitWaiting(final int sessions) {
        try (var sql = connect()) {
            for (int attempt = 0; attempt < 1000; attempt++) {
                if (sql.fetch("""
                        SELECT FROM pg_stat_activity
                        WHERE datname = current_database() AND wait_event_type = 'Lock'
                        """).size() == sessions) {
                    return;
                }
                sql.execute("SELECT pg_sleep(0.01)");
            }
        }
        throw new AssertionError("too few wait for a lock");
    }
```

- Frag ueber eine eigene Verbindung ohne offene Transaktion, denn in einer bleibt `pg_stat_activity` auf dem ersten
  Stand.
- Nicht staerker als noetig (`tests` 5 in `software-engineering`) heisst hier: `.forNoKeyUpdate()` oder wie oben ein
  `UPDATE` ohne Schluesselspalte. `.forUpdate()` haelt wegen des Fremdschluessels auch das Einfuegen auf.

Zwei gleichzeitige Versuche, dieselbe Bestellung anzulegen, haelt der Test mit einer Zeile auf, die er wieder verwirft.
Ohne `.onConflict(…).doNothing()` wird er jedes Mal rot:

```java
    @Test
    void twoAttemptsAtOncePlaceOneOrder() {
        try (var sql = _shop.connect()) {
            final Supplier<TestShop.Reply> attempt = () -> place(_customer, "Hafenstraße 1");
            sql.execute("BEGIN");
            sql.execute("SELECT set_config('shop.actor', 'system', true)");
            sql.insertInto(CUSTOMER_ORDER)
                    .set(CUSTOMER_ORDER.ID, ORDER)
                    .set(CUSTOMER_ORDER.CUSTOMER_ID, _customer)
                    .execute();
            final var first = CompletableFuture.supplyAsync(attempt);
            final var second = CompletableFuture.supplyAsync(attempt);
            // Both have found no order and now wait to insert it.
            _shop.awaitWaiting(2);
            sql.execute("ROLLBACK");

            assertThat(first.join().status()).isEqualTo(201);
            assertThat(second.join()).isEqualTo(first.join());
        }
        assertThat(_shop.mails(ORDER)).isEqualTo(1);
    }
```

**8. Pruef die Zeitueberschreitung mit derselben Sperre und kurzer Frist:**

```java
    @Test
    void givesUpAfterTheTimeLimit() {
        try (var shop = new TestShop(Duration.ofMillis(300)); var shipping = shop.connect()) {
            final var order = shop.placed(_customer);

            final var reply = shipping.transactionResult(transaction -> {
                shop.ship(transaction.dsl(), order);
                return shop.post(_customer, "/orders/" + order + "/cancel");
            });

            assertThat(reply.status()).isEqualTo(503);
            assertThat(reply.body()).contains("Das hat zu lange gedauert.");
        }
    }
```

**9. Trenn ein Repository erst nach der Absprache in Interface und Umsetzung.** Der Architekturtest erkennt Repositories
am Ende des Namens, deshalb steht die Technik hier vorn:

| Typ | Ort | Sichtbarkeit |
|---|---|---|
| `interface PriceRepository` | Paket des Fachgebiets | ohne `public` |
| `final class JooqPriceRepository` | daneben | ohne `public` |
| `final class FakePriceRepository` | dasselbe Paket im Testbaum | ohne `public` |

Ein Vorgang braucht trotzdem eine Datenbank, denn `Transactions` oeffnet eine echte Transaktion.

**10. Pruef eine Migration, die Zeilen aendert, mit `TestDatabase.createAt`.** Es migriert eine leere Datenbank bis zu
einem Stand, `migrateTo` geht weiter (`tests` 18 in `software-engineering`). Der Test liegt im Paket `database`:

```java
    @Test
    void trimsWhatIsStored() {
        try (var database = TestDatabase.createAt("1.1"); var sql = database.connect()) {
            sql.execute("SELECT set_config('shop.actor', 'test', false)");
            sql.execute("""
                    INSERT INTO sales.customer_order (customer_id, address)
                    VALUES (uuidv7(), ' Lindenweg 4 ')""");

            database.migrateTo("1.2");

            assertThat(sql.fetchValues("SELECT address FROM sales.customer_order")).hasToString("[Lindenweg 4]");
        }
    }
```

Nimm SQL-Text statt der erzeugten Klassen, denn `generated/` kennt nur den neuesten Stand.
