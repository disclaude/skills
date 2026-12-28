# Datenbank

## Transaktion

```go
// internal/postgres/postgres.go

// DB only reads: without ExecContext, Jet cannot run a plain write on it.
type DB struct {
	pool *pgxpool.Pool
	sql  *sql.DB
}

// Tx is an open transaction; only Write hands one out and ends it.
type Tx struct{ tx *sql.Tx }

func (d *DB) Write(
	ctx context.Context,
	actor Actor,
	change func(Tx) error,
) error {
	tx, err := d.sql.BeginTx(ctx, nil)
	if err != nil {
		return fmt.Errorf("begin: %w", err)
	}
	// Without effect after Commit; also runs when change panics.
	defer func() { _ = tx.Rollback() }()
	// true ends the setting with the transaction, so the pool carries no actor into the next one.
	if _, err := tx.ExecContext(
		ctx,
		"SELECT set_config('shop.actor', $1, true)",
		actor.text,
	); err != nil {
		return fmt.Errorf("set actor: %w", err)
	}
	if err := change(Tx{tx: tx}); err != nil {
		return err
	}
	if err := tx.Commit(); err != nil {
		return fmt.Errorf("commit: %w", err)
	}
	return nil
}
```

- `DB` reicht nur `QueryContext` weiter, `Tx` dazu `ExecContext`. `Commit` und `Rollback` gibt es aussen nicht.
- `shop.actor` lesen die Trigger aus `templates/header.sql` und `templates/deletion.sql` in `software-engineering`,
  siehe Vorlagen in [SKILL](../SKILL.md). Sie lehnen Schreiben ohne Ausloeser ab, so faellt auch ein
  `INSERT … RETURNING` ueber `DB` auf.
- Lies in `change` nur ueber `tx`. Ueber `db` siehst du den eigenen Stand nicht und brauchst eine zweite Verbindung.
- Braucht ein Vorgang mittendrin einen fremden Dienst (`transactions` 1), ruft er `Write` zweimal auf und den Dienst
  dazwischen. Ruf ihn nie im `change` eines anderen Vorgangs auf.
- Mehrere Zeilen sperrst du mit `ORDER_BY(products.ID).FOR(jet.UPDATE())`, nie in einer Schleife (`transactions` 3).
- Oeffne den Pool mit `pgxpool` und gib ihn mit `stdlib.OpenDBFromPool` an Jet. Grenzen stehen am `pgxpool`, nicht mit
  `SetMaxOpenConns`.

## Frist

```go
// internal/postgres/postgres.go, in Open
config.ConnConfig.RuntimeParams["statement_timeout"] = strconv.FormatInt(longest.Milliseconds(), 10)
```

- Eine Anfrage endet an ihrem `ctx`, siehe Eingang in [operation](operation.md). pgx bricht dann auch das Warten auf
  eine Sperre am Server ab und meldet `context.DeadlineExceeded`, der Eingang macht 503 daraus.
- Ein Job hat keinen solchen `ctx`. Ihn beendet `statement_timeout`, mit dem Code `57014` von PostgreSQL.
- Waehl `longest` laenger als die sechs Sekunden der Anfrage, etwa zehn. Sonst kommt `57014` zuerst, und aus 503 wird
  500.
- `Migrate` oeffnet eine eigene Verbindung und hat diese Frist nicht.
- Gib den `ctx` der Anfrage auch an den Client eines fremden Dienstes, dann zaehlt sein Aufruf zu den sechs Sekunden
  (`external-services` 4 in `software-engineering`). Setz ihm darin eine kuerzere Grenze:
  `context.WithTimeout(ctx, 3*time.Second)`.
- Laeuft nur diese kuerzere Grenze ab, melde den Ausfall als eigenen Fehler wie `ErrParcelUnavailable` und verpack die
  Ursache mit `%v`. Mit `%w` findet `refuse` darin `context.DeadlineExceeded` und antwortet mit dem
  Text zur Zeitueberschreitung. Beide ergeben 503, aber mit eigenem Text (`interface` 9).

## Constraint als Ausgang

`postgres.Constraint(err)` liest den Namen mit `errors.AsType[*pgconn.PgError](err)`, das Repository vergleicht:

```go
if postgres.Constraint(err) == "customer_order_reference_key" {
	return Order{}, ErrReferenceTaken
}
```

Nach einem verletzten Constraint ist die Transaktion verloren. Gib den Fehler zurueck, statt darin weiterzumachen.

`Error()` von `*pgconn.PgError` laesst `Detail` weg, dort steht die Zeile. Logg deshalb nur den Fehler, nie `Detail`
oder `Where`. Auch der Text selbst kann einen Wert nennen:
`invalid input syntax for type uuid: "kim@example.org"`. Wandle Eingaben deshalb mit `Parse…` um, bevor sie in eine
Abfrage gehen.

## Jet

- Erzeuge `gen/` mit [`cmd/jetgen`](../templates/cmd/jetgen/main.go): leere Datenbank, alle Migrationen, dann
  `GenerateDB` je Schema. [Ein Test](../templates/cmd/jetgen/main_test.go) erzeugt neu und vergleicht mit dem
  eingecheckten Stand.
- Setz im `init` von `internal/postgres` `qrm.GlobalConfig.StrictScan = true`. Sonst faellt eine gelesene Spalte ohne
  passendes Feld still weg.
- In ein Struct gelesen, meldet eine leere Antwort `qrm.ErrNoRows`. In einen Slice gelesen, meldet sie nichts.
- `AllColumns` nennt jede erzeugte Spalte, auch eine, die sonst niemand mehr nutzt. Bevor eine Migration sie entfernt
  (`database` 8), nimmt die Version davor sie heraus: `orders.AllColumns.Except(orders.Address)`.
- Schreib `NULL` mit `jet.NULL`. Was Jet nicht kennt, schreibst du mit `jet.Raw` und festem Text, nie mit Eingaben.
- Protokollier keine Abfragen, sie enthalten die Werte.

## Migration

Nimm [`migrate.go`](../templates/internal/postgres/migrate.go), es haelt die ersten drei Punkte ein.

- Leg das Schema `migration` vor dem ersten Lauf an und setz `SchemaName` und `MigrationsTable`. Sonst landet die
  Versionstabelle in `public`.
- Der Fehler von golang-migrate enthaelt das ganze SQL. Gib nur `database.Error.OrigErr` weiter.
- `Up` scheitert, wenn die Datenbank eine Migration weiter ist als das Programm. Eine gepinnte vorige Version muss dann
  trotzdem starten (`delivery` 5), deshalb vergleicht `isAhead` vorher die Staende.
- Bricht eine Migration ab, bleibt die Version `dirty`, und der naechste Start scheitert. Setz sie nie automatisch
  zurueck, ein Mensch prueft zuerst das Schema.

## SQLite

```go
address := "file:" + path +
	"?_txlock=immediate&_pragma=busy_timeout(5000)&_pragma=foreign_keys(1)&_pragma=journal_mode(wal)"
db, err := sql.Open("sqlite", address)
```

- SQL-Text ist hier erlaubt, bei PostgreSQL bleibt Jet Pflicht. Auch SQL-Text steht nur in `repository.go`.
- Den Schluessel erzeugt die Anwendung mit `uuid.NewV7()`, denn SQLite hat keine eingebaute UUIDv7.
- Fremdschluessel sind ohne `foreign_keys(1)` aus. Die Pragmas gehoeren in die Adresse, damit jede Verbindung sie hat.
- Beim Anlegen mit einer Kennung aus der Oberflaeche brauchst du kein `ON CONFLICT`. Mit `_txlock=immediate` wartet ein
  gleichzeitiger Versuch schon beim `BEGIN` und findet danach die Zeile. Ohne diese Angabe scheitert er beim Einfuegen
  sofort mit `SQLITE_BUSY`, trotz `busy_timeout`.
- Mit `SetMaxOpenConns(1)` wartet eine Abfrage ueber `db` in einer offenen Transaktion fuer immer. Nimm darin `tx`.
