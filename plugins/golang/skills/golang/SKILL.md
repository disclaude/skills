---
name: golang
version: 2
description: 'Was in Go anders geht als in `software-engineering`: festgelegte Bibliotheken (chi, Jet, pgx, slog, testify), ein Vorgang als Code, benannte Fehler, Tests gegen PostgreSQL, Linter, Fallen. Vor jeder Arbeit an Go-Code laden, zusammen mit `software-engineering`. Triggers auf Go, Golang, .go, go.mod, golangci-lint, Handler, golang-migrate, goroutine, SQLite, Wails, OOM beim Build.'
---

# golang

Zusatz zum Skill `software-engineering`. Lies zuerst dort die Regeln zur Aufgabe, dann hier, was Go anders macht. Ohne
`software-engineering` ist dieser Skill unvollstaendig.

## Bibliotheken

| Aufgabe | Festgelegt | Nicht |
|---|---|---|
| Router | `go-chi/chi/v5` | andere Router |
| SQL bei PostgreSQL | `go-jet/jet/v2`, erzeugt aus der migrierten Datenbank nach `gen/`, eingecheckt | SQL-Text, ORM |
| Treiber | `jackc/pgx/v5`, fuer Jet ueber `pgx/v5/stdlib` auf demselben Pool | `lib/pq` als Treiber |
| Migration | `golang-migrate/migrate/v4`, eingebettet mit `embed`, nur `.up.sql` | `.down.sql`, CLI im Betrieb |
| SQLite | `modernc.org/sqlite`, ohne cgo, SQL-Text erlaubt | `mattn/go-sqlite3` |
| Konfiguration | `kelseyhightower/envconfig`, nur zum Einlesen | dessen `required` |
| Logging | `log/slog` | `log`, `zap`, `zerolog`, `logrus` |
| Kennungen | `google/uuid` als Typ, erzeugt von PostgreSQL oder im Browser, bei SQLite von der Anwendung mit `uuid.NewV7()` | `uuid.New()` fuer Schluessel |
| Eingabe pruefen | eigene Typen mit `Parse…` | `validator`-Tags |
| WebSocket | `coder/websocket` | `gorilla/websocket` |
| Tests | `stretchr/testify`, nur `assert` und `require` | `testify/mock`, `testcontainers` |
| Desktop | `wailsapp/wails/v3`, exakt gepinnt | v2 |

- Nimm eine Bibliothek erst auf, wenn der erste Vorgang sie braucht. Ein kleiner Dienst ohne Datenbank kommt mit der
  Standardbibliothek aus, dann auch mit deren Router.
- Schreib in `go.mod` die `go`-Zeile exakt, etwa `go 1.27.5`. Eine `toolchain`-Zeile gibt es nur, wenn sie davon
  abweicht, eine gleiche entfernt Go.
- Bau, teste und linte ueber den Befehl des Repos, nicht mit einem eigenen Aufruf von `go`.

## Abweichungen von `software-engineering`

| `software-engineering` | In Go |
|---|---|
| Ergebnis als Union (`CancelResult`) | `(Order, error)` mit benannten Fehlern: `ErrAlreadyShipped` |
| Vorgang | Methode am Fachtyp, kleingeschrieben: `orders.cancel`. So fuehrt von aussen nur der Zugang hinein. |
| Schicht als eigene Klasse | Datei im Paket des Fachgebiets: `access.go`, `orders.go`, `order.go`, `repository.go` |
| Innerer Vorgang schliesst sich der Transaktion an | Er bekommt sie als Parameter `tx`, wie `stock.Release`. |
| Unveraenderlich per Schluesselwort | Kleingeschriebene Felder, Methoden am Wert statt am Zeiger. Prueft das Review. |
| Fehlender Wert | `(T, bool)` im Speicher, `ErrNotFound` aus dem Repository. Nie `nil, nil`. |
| Jeder Fall einer Union | `exhaustive` im Linter, dazu ein Fehler nach dem `switch` |
| Geld | struct aus `Amount int64` und `Currency string`, nie `float64` |
| Gemeinsamer Typ `Versioned` | `header.Versioned`, eingebettet in Fachtyp und Antwort |
| Zurueckgegebene Ablehnung speichert | Hier nicht: Sie ist ein Fehler, und `Write` rollt bei jedem Fehler zurueck. |
| Interface an der Aussengrenze | Es steht beim Nutzer, nicht beim Anbieter, und hat nur dessen Methoden. |

## Details

| Thema | Datei | Lesen bei |
|---|---|---|
| **Ein Vorgang ganz** | [`references/operation.md`](references/operation.md) | Route, Zugang, Vorgang, Anlegen, Fachregel, Repository, Fehler |
| **Datenbank** | [`references/database.md`](references/database.md) | Transaktion, Jet, Migration, SQLite |
| **Tests** | [`references/tests.md`](references/tests.md) | jedem Test |
| **Sicherheit** | [`references/security.md`](references/security.md) | Anmeldung, Sitzung, Passwort, Anfrage von anderer Seite, Datei oder Adresse vom Nutzer |
| **Architekturpruefung** | [`references/architecture.md`](references/architecture.md) | neuem Projekt, neuem Paket, neuer Regel |
| **Fallen** | [`references/pitfalls.md`](references/pitfalls.md) | JSON, HTTP, Konfiguration, Start und Ende, Speicher beim Build |

## Vorlagen

Lauffaehiger Code. Kopier ihn in ein neues Projekt mit PostgreSQL an denselben Pfad und ersetz `acme.example/shop`,
`acme/shop`, `shop_` und die Schemas in `cmd/jetgen`.

Die Trigger fuer den Kopf einer Zeile und das Protokoll der Loeschungen bringt `software-engineering` mit: Kopier dessen
`templates/header.sql` und `templates/deletion.sql` nach `internal/postgres/migrations/` als `0001_header.up.sql` und
`0002_deletion.up.sql` und ersetz dort `shop.actor`. Hat keine Tabelle einen Kopf, lass beide weg. Dann entfallen auch
`header.Versioned`, `actor` und `set_config`.

| Datei unter [`templates/`](templates/) | Zweck |
|---|---|
| [`internal/postgres/migrate.go`](templates/internal/postgres/migrate.go) | Migrationen beim Start, auch an einer schon neueren Datenbank, Adresse lesen |
| [`internal/postgres/postgrestest/postgrestest.go`](templates/internal/postgres/postgrestest/postgrestest.go) | eigene Datenbank je Test |
| [`cmd/jetgen/main.go`](templates/cmd/jetgen/main.go) und [`main_test.go`](templates/cmd/jetgen/main_test.go) | `gen/` erzeugen und pruefen |

Alle Beispiele stammen aus dem erfundenen Projekt `acme/shop`.
