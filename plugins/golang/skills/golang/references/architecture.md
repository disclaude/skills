# Architekturpruefung

| Was | Womit |
|---|---|
| Importe | `depguard` |
| Aufrufe | `forbidigo` mit `analyze-types` |
| Zugriff von aussen auf Vorgang und Repository, Kreise | Compiler: Kleinschreibung, Importregel |
| Signaturen, Vollstaendigkeit | ab dem zweiten Fachgebiet Tests `TestRule_…` in `internal/archtest` mit `go/parser` |

```yaml
# .golangci.yml
version: "2"
linters:
  default: standard
  enable: [depguard, exhaustive, forbidigo]
  settings:
    depguard:
      rules:
        database:
          files: ["$all", "!**/internal/postgres/**", "!**/repository.go", "!**/gen/**", "!**/cmd/jetgen/**"]
          deny:
            - {pkg: database/sql, desc: "only repository.go and internal/postgres reach the database"}
            - {pkg: github.com/jackc/pgx, desc: "only internal/postgres knows the driver"}
            - {pkg: github.com/go-jet/jet, desc: "only repository.go builds statements"}
            - {pkg: acme.example/shop/gen, desc: "a row ends in repository.go"}
        http:
          files: ["**/internal/**", "!**/internal/api/**", "!$test"]
          deny:
            - {pkg: net/http$, desc: "only internal/api and clients of other services speak HTTP"}
        entrance:
          files: ["**/internal/api/**", "!$test"]
          deny:
            - {pkg: acme.example/shop/internal/postgres, desc: "the entrance calls an access"}
        sales-tables:
          files: ["**/internal/**", "!**/internal/order/**", "!$test"]
          deny:
            - {pkg: acme.example/shop/gen/sales/, desc: "ask internal/order"}
        catalog-tables:
          files: ["**/internal/**", "!**/internal/product/**", "!$test"]
          deny:
            - {pkg: acme.example/shop/gen/catalog/, desc: "ask internal/product"}
        stock-tables:
          files: ["**/internal/**", "!**/internal/stock/**", "!$test"]
          deny:
            - {pkg: acme.example/shop/gen/stock/, desc: "ask internal/stock"}
        libraries:
          files: ["$all"]
          deny:
            - {pkg: log$, desc: "log/slog"}
            - {pkg: github.com/stretchr/testify/mock, desc: "no mock library"}
            - {pkg: go.uber.org/mock, desc: "no mock library"}
    forbidigo:
      analyze-types: true
      forbid:
        - {pattern: '^fmt\.Print(f|ln)?$', msg: "log/slog or a given io.Writer"}
        - {pattern: '^http\.(Get|Head|Post|PostForm|DefaultClient)$', msg: "no timeout; take a *http.Client"}
        - {pattern: '^time\.Sleep$', msg: "wait for an event, set the clock in a test"}
        - {pattern: '^time\.(Now|Since|Until)$', msg: "take the time from the given clock"}
        - {pattern: '^(postgres\.)?(DB|Tx)\.(Exec|Query)Context$', msg: "Jet builds the statement"}
  exclusions:
    rules:
      - {path: '_test\.go', linters: [forbidigo], text: Jet builds}
      - {path: '_test\.go|^cmd/', linters: [forbidigo], text: given clock}
formatters:
  enable: [gofmt, goimports]
```

`time.Since` und `time.Until` lesen die Uhr ebenfalls. Mit der uebergebenen Uhr heisst es `now().Sub(began)`. `cmd/` ist
ausgenommen, weil der Start dort `time.Now` uebergibt. Tests sind es, weil sie echte Dauern und Obergrenzen messen.

Jedes Fachgebiet bekommt eine Regel wie `stock-tables`, benannt nach seinem Schema. So liest nur sein eigenes Repository
dieses Schema, und ein Join auf fremde Tabellen ist rot.

Bekommt ein fremder Dienst einen Client, nimm dessen Paket in `http` aus und verbiete die Bibliothek des Anbieters
ueberall sonst. Oeffnet ein eigenes Paket SQLite, nimm es in `database` aus.

## Was der Linter nicht sieht

Der Linter gilt ab der ersten Zeile. Kommt zu `order` ein zweites Fachgebiet wie `stock`, pruefen eigene Tests dazu:

- **Zeile im Ergebnis:** Kein Ergebnis einer Methode von `repository` nennt einen Typ aus `gen/`. Durch `:=` kommt die
  Zeile sonst ohne Import in den Vorgang.
- **Fehler ohne Status:** Jedes exportierte `Err…` unter `internal/` steht in `refusals`.

Unabhaengig davon gilt immer, siehe `security.md` in `software-engineering`:

- **Route ohne Anmeldung:** `chi.Walk` geht alle Routen durch. Ohne Sitzung antwortet jede mit 401, ausser den
  oeffentlichen auf einer Liste im Test.

Jeder dieser Tests zaehlt, was er gefunden hat, und scheitert bei zu wenig.

## Fallen

- `golangci-lint` muss mit mindestens der Go-Version der `go`-Zeile gebaut sein, sonst bricht es ab. Zieh beide
  zusammen hoch und pinn die Version samt Pruefsumme.
- Version 2 liest keine Konfiguration der Version 1. `gofmt` und `goimports` stehen unter `formatters`.
- `pkg` ist ein Praefix. `log` ohne `$` verbietet auch `log/slog`.
