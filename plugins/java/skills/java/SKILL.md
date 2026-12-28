---
name: java
version: 2
description: 'Was in Java anders geht als in `software-engineering`: festgelegte Bibliotheken (Javalin, jOOQ, Flyway, Jackson, Log4j2, JUnit, AssertJ), ein Vorgang als Code, Ausgaenge als sealed interface, Tests gegen PostgreSQL, ArchUnit, Fallen. Vor jeder Arbeit an Java-Code laden, zusammen mit `software-engineering`. Triggers auf Java, .java, pom.xml, Maven, HikariCP, record, Optional, ImmutableList, Checkstyle, Fat JAR.'
---

# java

Zusatz zum Skill `software-engineering`. Lies zuerst dort die Regeln zur Aufgabe, dann hier, was Java anders macht. Ohne
`software-engineering` ist dieser Skill unvollstaendig.

## Bibliotheken

| Aufgabe | Festgelegt | Nicht |
|---|---|---|
| Sprache | JDK 25, `maven.compiler.release` | `source` und `target` |
| HTTP-Server | `io.javalin:javalin` 7 | Spring, eigene Servlets |
| SQL bei PostgreSQL | `org.jooq:jooq`, erzeugt aus der migrierten Datenbank nach `generated/`, eingecheckt | SQL-Text, ORM |
| Verbindung | `com.zaxxer:HikariCP`, `org.postgresql:postgresql` | |
| Migration | `org.flywaydb:flyway-core` mit `flyway-database-postgresql`, beim Start | ein zweites Migrationssystem |
| JSON | Jackson 2 mit `jdk8`, `jsr310` und `eclipse-collections` | ein zweiter `ObjectMapper` |
| Listen | Eclipse Collections, `ImmutableList` nach aussen | `java.util.List` als Rueckgabetyp |
| Konfiguration | `com.github.zrdj:java-properties` | `avaje-config` in neuen Projekten |
| Logging | `slf4j-api`, darunter Log4j2 mit `JsonTemplateLayout` | Logback, `System.out` |
| Passwoerter | `com.password4j:password4j` | eigene Hashes |
| Mail | `org.simplejavamail:simple-java-mail` | |
| Aufruf fremder Dienste | OkHttp 5, mit Maven `com.squareup.okhttp3:okhttp-jvm`, dort ist `okhttp` leer | `java.net.http.HttpClient`, Retrofit in neuen Projekten |
| Aktoren, falls noetig | `pekko-actor-typed`, nur die Typed-API | Classic-API |
| Tests | JUnit 6, AssertJ | Mockito, WireMock, H2 |
| Architektur | ArchUnit, dazu Checkstyle fuer `final` | |
| Verdrahtung | Konstruktor, von Hand im Start | Injection in neuen Projekten |

- Nimm eine Bibliothek erst auf, wenn der erste Vorgang sie braucht.
- Beginn mit einem Maven-Modul. Ein zweites braucht einen eigenen Grund, etwa ein zweites Programm.
- Bau und teste ueber den Befehl des Repos, nicht mit einem eigenen Aufruf von `mvn`.
- Ein bestehendes Repo bleibt bei dem, was es nutzt, etwa `jusecase-inject`, Ebean, `avaje-config`, Retrofit oder
  Testcontainers. Dafuer bekommt der Devcontainer den Docker-Socket, eine Ausnahme, die mit Grund neben dem Eintrag
  steht. Fallen der Injection stehen in [pitfalls](references/pitfalls.md).

## Abweichungen von `software-engineering`

| `software-engineering` | In Java |
|---|---|
| Felder in den Beispielen ohne Vorsatz | Private Felder beginnen mit `_`: `_orders`. Komponenten eines `record` nicht. |
| Enum | Werte in PascalCase: `OrderStatus.Shipped` |
| Schichten sind eigene Klassen | Sie liegen je Fachgebiet in einem Paket. Oeffentlich sind nur Zugang, Fachtypen, Ergebnisse, `…Module` und, was ein anderes Fachgebiet braucht: ein Vorgang wie `ReleaseStockUsecase` oder ein `…Lookup`. Den Rest haelt der Compiler zurueck. |
| Benannter Fehler, Union | Je Vorgang ein `sealed interface`, je Ausgang ein `record`. Exceptions bleiben fuer Unerwartetes. |
| Jeder Ausgang hat einen Status | Der Compiler prueft es: `switch` ueber das Ergebnis ohne `default`. |
| Innerer Vorgang schliesst sich an | Ueber einen `ScopedValue`, ohne Parameter. Er gilt nur im selben Thread. |
| Geld | `record Money(long amount, Currency currency)` mit `java.util.Currency`, nie `double`. Die Nachkommastellen nennt `getDefaultFractionDigits()`. |
| Kopf einer Zeile im gemeinsamen Typ | `record Versioned` als Komponente, im JSON flach mit `@JsonUnwrapped`, nie als Basisklasse |
| Datentypen unveraenderlich | `record`. Alle uebrigen Klassen sind `final`, geprueft von ArchUnit. |
| Fehlender Wert | `Optional`, auch als Komponente eines gelesenen `record` und als Parameter |

## Details

| Thema | Datei | Lesen bei |
|---|---|---|
| **Ein Vorgang ganz** | [`references/operation.md`](references/operation.md) | Route, Zugang, Vorgang, Anlegen, Fachregel, Repository, Fehler |
| **Datenbank** | [`references/database.md`](references/database.md) | Transaktion, Zeitlimit, Constraint, jOOQ, Migration |
| **Tests** | [`references/tests.md`](references/tests.md) | jedem Test |
| **Sicherheit** | [`references/security.md`](references/security.md) | Anmeldung, Sitzung, Passwort, Anfrage von anderer Seite, Datei oder Adresse vom Nutzer |
| **Architekturpruefung** | [`references/architecture.md`](references/architecture.md) | neuem Projekt, neuem Paket, neuer Regel |
| **Fallen** | [`references/pitfalls.md`](references/pitfalls.md) | JSON, HTTP, Logging, Start und Ende, Build, Injection |

## Vorlagen

Lauffaehiger Code unter [`templates/`](templates/). Kopier ihn in ein neues Projekt an denselben Pfad und ersetz
`example.acme` samt `artifactId` `shop`, `acme/shop`, `shop_`, `shop.actor`, den Datenbankbenutzer `shop` in
`TestDatabase` und die Schemas `sales`, `catalog` und `stock`. Die Versionen in `pom.xml` hebst du dabei auf den
neuesten Stand.

`Application`, `HttpServer`, `Answers` und `Settings` sind der Anfang: So wie sie sind, startet das Programm, migriert
und beantwortet `/healthz` und `/healthz/full`. Fachgebiete, Routen, Ausgaenge und Einstellungen kommen dort dazu, siehe
[operation](references/operation.md).

Die Trigger fuer den Kopf einer Zeile und das Protokoll der Loeschungen bringt `software-engineering` mit: Kopier dessen
`templates/header.sql` und `templates/deletion.sql` nach `src/main/resources/database/migration/` als `V1_0__header.sql`
und `V1_1__deletion.sql` und ersetz auch dort `shop.actor`.

Hat keine Tabelle einen Kopf, lass beide Dateien weg und loesch `Versioned` und `Actor`, dazu den Parameter `actor` und
die Zeile mit `set_config` in `Database` und `Transactions` sowie das Schema `audit` in `pom.xml`. `run` bekommt dann
nur die Arbeit.

| Datei | Zweck |
|---|---|
| [`pom.xml`](templates/pom.xml) | Abhaengigkeiten, Checkstyle, Auslieferung, Profil `jooq` |
| [`jooq-codegen.xml`](templates/jooq-codegen.xml) | was erzeugt wird, fuer Profil und Test dieselbe Datei |
| [`Application`](templates/src/main/java/example/acme/shop/Application.java), [`Settings`](templates/src/main/java/example/acme/shop/Settings.java), [`Secret`](templates/src/main/java/example/acme/shop/Secret.java) | Start und Ende, Version und Commit in der ersten Zeile, alle fehlenden Variablen auf einmal |
| `database/`: [`Database`](templates/src/main/java/example/acme/shop/database/Database.java), [`Transactions`](templates/src/main/java/example/acme/shop/database/Transactions.java), [`DatabaseFailures`](templates/src/main/java/example/acme/shop/database/DatabaseFailures.java) und ihre Typen | Pool, Migration, Transaktion, Fehler lesen |
| [`Versioned`](templates/src/main/java/example/acme/shop/Versioned.java) | Kopf einer Zeile als Typ |
| `api/`: [`HttpServer`](templates/src/main/java/example/acme/shop/api/HttpServer.java), [`Answers`](templates/src/main/java/example/acme/shop/api/Answers.java) | Eingang, Status und Text je Fehler und `App-Version`, auch wenn Jetty selbst ablehnt, Sperre fuer andere Seiten |
| [`Health`](templates/src/main/java/example/acme/shop/api/Health.java) | `/healthz/full`, Ergebnis zehn Sekunden gemerkt |
| `api/`: [`Json`](templates/src/main/java/example/acme/shop/api/Json.java), [`Answer`](templates/src/main/java/example/acme/shop/api/Answer.java), [`InvalidInput`](templates/src/main/java/example/acme/shop/api/InvalidInput.java) | JSON streng lesen, Form der Antwort |
| [`TestDatabase`](templates/src/test/java/example/acme/shop/database/TestDatabase.java) | eigene Datenbank je Test |
| [`TestClock`](templates/src/test/java/example/acme/shop/TestClock.java) | Uhr, die der Test stellt |
| [`ApplicationTest`](templates/src/test/java/example/acme/shop/ApplicationTest.java), [`HttpServerTest`](templates/src/test/java/example/acme/shop/api/HttpServerTest.java), [`HealthTest`](templates/src/test/java/example/acme/shop/api/HealthTest.java), [`DatabaseCheckTest`](templates/src/test/java/example/acme/shop/database/DatabaseCheckTest.java) | erste Logzeile, `App-Version` je Status, Ausfall der Datenbank |
| [`GeneratedCodeTest`](templates/src/test/java/example/acme/shop/database/GeneratedCodeTest.java) | `generated/` passt zu den Migrationen |
| [`ArchitectureTest`](templates/src/test/java/example/acme/shop/ArchitectureTest.java), [`checkstyle.xml`](templates/checkstyle.xml) | Architektur und `final` |
| [`log4j2.xml`](templates/src/main/resources/log4j2.xml), [`log-layout.json`](templates/src/main/resources/log-layout.json) | eine JSON-Zeile je Ereignis |
| [`junit-platform.properties`](templates/src/test/resources/junit-platform.properties) | parallel, in zufaelliger Reihenfolge |

Alle Beispiele stammen aus dem erfundenen Projekt `acme/shop`.
