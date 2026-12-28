# Datenbank

## Transaktion

Nimm [`Database`](../templates/src/main/java/example/acme/shop/database/Database.java) und
[`Transactions`](../templates/src/main/java/example/acme/shop/database/Transactions.java). Der Kern:

```java
    private final ScopedValue<DSLContext> _open = ScopedValue.newInstance();

    /** Sees the changes of the open transaction, if there is one. */
    public DSLContext read() {
        return _open.orElse(_dsl);
    }

    public DSLContext write() {
        return _open.orElseThrow(() -> new IllegalStateException("write outside of a transaction"));
    }

    <T> T inTransaction(final Actor actor, final Supplier<T> work) {
        if (_open.isBound()) {
            return work.get();
        }
        return _dsl.transactionResult(transaction -> {
            final var dsl = transaction.dsl();
            dsl.execute("SET TRANSACTION READ WRITE");
            // true ends the setting with the transaction, so the pool carries no actor into the next one.
            dsl.execute("SELECT set_config('shop.actor', ?, true)", actor.text());
            return ScopedValue.where(_open, dsl).call(work::get);
        });
    }
```

- Der Vorgang bekommt `Transactions` und kann damit kein SQL ausfuehren. Das Repository bekommt `Database`.
- Schreiben ueber `read()` lehnt PostgreSQL ab, weil jede Verbindung mit `default_transaction_read_only=on` beginnt.
- Starte in `run` keinen Thread und kein `CompletableFuture`: Dort ist keine Transaktion offen, `write()` wirft.
- Ein innerer Vorgang schliesst sich an, dann zaehlt der `actor` des aeusseren. `transaction(…)` von jOOQ selbst wuerde
  in der offenen Transaktion einen Savepoint setzen. Ruf es nur in `Database` auf.
- Braucht ein Vorgang mittendrin einen fremden Dienst (`transactions` 1), ruft er `run` zweimal auf und den Dienst
  dazwischen. Ruf ihn nie aus einem anderen Vorgang auf: Beide `run` schloessen sich dort still an.
- Mehrere Zeilen sperrst du mit `.orderBy(PRODUCT.ID).forUpdate()`, nie in einer Schleife (`transactions` 3).
- `shop.actor` lesen die Trigger aus `templates/header.sql` und `templates/deletion.sql` in `software-engineering`.
  Wohin die Dateien kommen und was ohne Kopf entfaellt, steht unter Vorlagen in [SKILL](../SKILL.md).

## Zeitlimit

`Database` setzt `statement_timeout` je Verbindung und dieselbe Frist fuer das Warten auf eine freie Verbindung im
Pool. `Settings` nimmt drei Sekunden: Beides nacheinander dauert sechs, der Browser gibt nach acht auf. Die Frist gilt
je Befehl. Eine Frist fuer die ganze Anfrage gibt es nicht, mehrere langsame Befehle dauern zusammen laenger. Beides
erkennt `DatabaseFailures.isTimeout`, der Eingang macht 503 daraus. `Database.migrate` geht am Pool vorbei und hat
keine Frist.

Die sechs Sekunden sind damit verbraucht. Wartet in derselben Anfrage ein Nutzer auf einen fremden Dienst, senk die
Frist in `Settings`, siehe `external-services` 4 in `software-engineering`. Beispiel: Zwei Sekunden fuer die
Verbindung, zwei fuer die Sperre und zwei fuer den Paketdienst. Wie du den Aufruf begrenzt, steht unter HTTP in
[pitfalls](pitfalls.md).

## Constraint als Ausgang

```java
// OrderRepository.save
        } catch (final DataAccessException failure) {
            final var constraint = DatabaseFailures.violatedConstraint(failure);
            if (constraint.filter("customer_order_reference_key"::equals).isPresent()) {
                throw new ReferenceTaken(failure);
            }
            throw failure;
        }
```

```java
// ChangeReferenceUsecase.execute
        try {
            return _transactions.run(actor, () -> {
```

```java
        } catch (final ReferenceTaken _) {
            return new ChangeReferenceResult.ReferenceTaken();
        }
```

Nach einem verletzten Constraint ist die Transaktion verloren. Deshalb verlaesst `ReferenceTaken` sie als Exception, und
erst ausserhalb wird ein Ausgang daraus.

## jOOQ

- Erzeuge `generated/` nach jeder Aenderung einer Migration mit dem Profil `jooq` aus
  [`pom.xml`](../templates/pom.xml): `mvn -P jooq generate-sources`. Es leert die Datenbank unter `JOOQ_DATABASE_URL`,
  migriert sie und erzeugt den Code. Gib ihm eine eigene Datenbank, nie die der Entwicklung.
- Erzeug den Code nicht aus einem Test oder Programm desselben Moduls: Entfernt eine Migration eine Spalte, uebersetzt
  das Modul nicht mehr, und der Erzeuger laeuft nicht.
- [`GeneratedCodeTest`](../templates/src/test/java/example/acme/shop/database/GeneratedCodeTest.java) erzeugt neu und
  vergleicht mit dem eingecheckten Stand.
- Ein neues Fachgebiet steht an drei Stellen: `jooq-codegen.xml`, `<schemas>` im Profil und `SCHEMAS` in
  [`ArchitectureTest`](../templates/src/test/java/example/acme/shop/ArchitectureTest.java).
- Gib Schema und Tabelle verschiedene Namen, etwa `sales.customer_order`. Heissen beide `booking`, erzeugt jOOQ die
  Konstante `BOOKING_` fuer die Tabelle.
- Erzeugte Enums heissen `Db…`, damit `DbOrderStatus` und `OrderStatus` in einer Datei stehen koennen.
- Nimm `returning()` statt `store()` mit erneutem Laden. So kommen Schluessel, Version und Zeiten in einem Schritt
  zurueck.
- `selectFrom` und `returning()` nennen jede erzeugte Spalte, auch eine, die sonst niemand mehr nutzt. Bevor eine
  Migration sie entfernt (`database` 8), nimmt die Version davor sie in `jooq-codegen.xml` heraus:
  `<excludes>sales\.customer_order\.address</excludes>` mit `<includeExcludeColumns>true</includeExcludeColumns>`.
- Schliess `generated/` in `.editorconfig` vom Formatter aus. Umsortierte Felder verschieben die Spalten.

## Migration

- Dateien heissen `V1_0__orders.sql` und liegen unter `src/main/resources/database/migration`.
- Schreib `CREATE SCHEMA IF NOT EXISTS`, denn das Profil `jooq` leert Schemas, laesst sie aber stehen.
- Eine gepinnte vorige Version startet auch an einer neueren Datenbank (`delivery` 5): Flyway uebergeht Migrationen, die
  neuer sind als die eigenen. Stell `ignoreMigrationPatterns` deshalb nicht um.
- `defaultSchema("migration")` legt die Verlaufstabelle von Flyway an, sonst landet sie in `public`.
