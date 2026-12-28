# Tests

```go
// internal/api/orders_test.go
func TestMain(m *testing.M) { postgrestest.Main(m) }

func TestCancelOrder_AShippedOrderStays(t *testing.T) {
	t.Parallel()
	shop, who := start(t), newCustomer()
	placed := shop.shipped(who)

	status, answer := shop.post(
		who,
		"/orders/"+placed.ID().String()+"/cancel",
		"",
	)

	assert.Equal(
		t,
		http.StatusConflict,
		status,
	)
	assert.JSONEq(
		t,
		`{"errors":[{"field":null,"message":"Die Bestellung ist schon versandt."}]}`,
		answer,
	)
	assert.Equal(
		t,
		"shipped",
		shop.stored(placed),
	)
}
```

`start` baut die Anwendung wie `main`, mit eigener Datenbank, und ruft die Routen mit `httptest` auf. `stored` liest den
Status aus der Datenbank.

**1. Gib jedem Test eine eigene Datenbank, geklont aus einer migrierten Vorlage.** Der Klon dauert Millisekunden, die
Migrationen laufen einmal.

- Nimm [`postgrestest`](../templates/internal/postgres/postgrestest/postgrestest.go). `Main` migriert
  `shop_template_{hash der Migrationen}` und ruft dann `m.Run()`, `New` gibt die Adresse des Klons zurueck.
- Ersetzt wird nur eine halb gebaute Vorlage mit demselben Namen, denn eine andere kann einem anderen Checkout auf
  demselben Server gehoeren.
- Alte Vorlagen bleiben deshalb liegen, je Stand der Migrationen eine. Du erkennst sie am Anfang `shop_template_` und
  `datistemplate` in `pg_database`. Laeuft kein Test, darfst du alle loeschen, der naechste Lauf baut seine neu: erst
  `ALTER DATABASE … IS_TEMPLATE false`, dann `DROP DATABASE`.
- Go startet die Testpakete gleichzeitig. `pg_advisory_lock` laesst nur eines die Vorlage bauen.
- `IS_TEMPLATE true` kommt erst nach den Migrationen, so faellt ein abgebrochener Bau auf.
- `ALLOW_CONNECTIONS false` gehoert dazu, denn `CREATE DATABASE … TEMPLATE` scheitert bei offener Verbindung.

**2. Nimm die PostgreSQL, die neben dem Entwicklungscontainer laeuft, kein `testcontainers`.** Das braeuchte den
Docker-Socket im Container. `TEST_DATABASE_URL` nennt ihre Adresse, etwa `postgres://postgres@db:5432/postgres`. Der
Benutzer muss Datenbanken anlegen duerfen.

**3. Lauf immer mit `-count=1 -shuffle=on`, in der CI einmal und dann mit `-race`.** Ohne `-count=1` merkt sich Go ein
Ergebnis, obwohl sich die Datenbank geaendert hat. Ohne `-shuffle=on` laufen die Tests immer in der Reihenfolge der
Datei, und eine Abhaengigkeit zwischen ihnen faellt nicht auf.
Beispiel: Die CI ruft nur `go test -race -count=1 -shuffle=on ./...` auf, keinen zweiten Schritt ohne `-race`. Bei einem
Fehler nennt die Ausgabe die Zahl, mit der `-shuffle=<Zahl>` dieselbe Reihenfolge wiederholt.
Nach der Ausnahme in `tests` 6 in `software-engineering` steht `-race` nur im eigenen Pruefbefehl. Der Lauf auf dem
Branch testet dann ohne, mit `CGO_ENABLED=0`, denn `-race` braucht cgo und einen C-Compiler, die uebrigen Tests nicht.

**4. Nimm `require` fuer Voraussetzungen, `assert` fuer die Pruefung.** `require` bricht mit `t.FailNow` ab, das gilt
nur in der Goroutine des Tests. In anderen nimm `assert`.

**5. Uebergib die Uhr als `now func() time.Time` im Konstruktor.** Wartet der Code auch, nimm ein Interface mit `Now`
und `Tick`. Das ist kein Ersatz fuer eigenen Code, siehe `tests.md` in `software-engineering`.

**6. Schreib Tabellentests nur, wenn alle Faelle gleich ablaufen.** Eigene Ausgaenge bekommen eigene Tests mit Namen
wie `TestCancelOrder_AShippedOrderStays`. Die Tests auf fremde Daten (`backend-layers` 5) heissen etwa
`TestCancelOrder_AForeignOrderStays` und `TestListOrders_ShowsNoForeignOrder`. Ein Paket fuer Given/When/Then
gibt es nicht.

**7. Ersetz einen fremden Dienst mit `httptest.NewServer`.** So laufen auch Client, Zeitlimit und Lesen der Antwort mit.
Ist der Ersatz eines Repositorys abgesprochen, bleibt dessen Interface kleingeschrieben im Paket des Fachgebiets. Der
Ersatz und sein Test liegen dort in `_test.go`, mit demselben `package` ohne `_test`.

**8. Halt die Sperre im Test selbst, um Gleichzeitigkeit zu pruefen.** Ohne `FOR(jet.UPDATE())` in `lock` wird dieser
Test jedes Mal rot:

```go
func TestCancelOrder_WaitsForAShipmentInProgress(t *testing.T) {
	t.Parallel()
	shop, who := start(t), newCustomer()
	placed := shop.placed(who)
	status := make(chan int, 1)
	ship := func(tx postgres.Tx) error {
		// The update holds the lock until ship returns.
		require.NoError(t, shop.ship(tx, placed))
		go func() {
			code, _ := shop.post(
				who,
				"/orders/"+placed.ID().String()+"/cancel",
				"",
			)
			status <- code
		}()
		require.Eventually(
			t,
			shop.waiting,
			10*time.Second,
			10*time.Millisecond,
		)
		return nil
	}

	require.NoError(t, shop.db.Write(
		t.Context(),
		postgres.System,
		ship,
	))

	assert.Equal(
		t,
		http.StatusConflict,
		<-status,
	)
	assert.Equal(
		t,
		"shipped",
		shop.stored(placed),
	)
}
```

`waiting` fragt ueber `db`, nicht ueber `tx`, ob `pg_stat_activity` fuer `current_database()` eine Zeile mit
`wait_event_type = 'Lock'` hat. In einer Transaktion bleibt diese Sicht auf dem ersten Stand stehen. Die eigene
Datenbank je Test schliesst fremde Sperren aus.

Nicht staerker als noetig (`tests` 5 in `software-engineering`) heisst hier: `FOR NO KEY UPDATE` oder wie oben ein
`UPDATE` ohne Schluesselspalte. `FOR UPDATE` haelt wegen des Fremdschluessels auch das Einfuegen auf.

Zwei gleichzeitige Versuche, dieselbe Bestellung anzulegen, haelt der Test mit einer Zeile auf, die er wieder verwirft.
Ohne `ON_CONFLICT(orders.ID).DO_NOTHING()` wird er jedes Mal rot:

```go
func TestPlaceOrder_TwoAttemptsAtOncePlaceOneOrder(t *testing.T) {
	t.Parallel()
	shop, who := start(t), newCustomer()
	replies := make(chan reply, 2)
	undone := errors.New("undone")
	hold := func(tx postgres.Tx) error {
		_, err := tx.ExecContext(
			t.Context(),
			"INSERT INTO sales.customer_order (id, customer_id, status) VALUES ($1, $2, 'open')",
			newOrder,
			who.String(),
		)
		require.NoError(t, err)
		for range 2 {
			go func() {
				replies <- shop.place(
					who,
					newOrder,
					"Hafenstraße 1",
				)
			}()
		}
		// Both have found no order and now wait to insert it.
		require.Eventually(
			t,
			func() bool { return shop.waitingCount() == "2" },
			10*time.Second,
			10*time.Millisecond,
		)
		return undone
	}

	require.ErrorIs(t, shop.db.Write(
		t.Context(),
		postgres.System,
		hold,
	), undone)

	first, second := <-replies, <-replies
	assert.Equal(
		t,
		http.StatusCreated,
		first.status,
	)
	assert.Equal(
		t,
		first,
		second,
	)
	assert.Equal(
		t,
		"1",
		shop.mails(),
	)
}
```

`waitingCount` ist die Abfrage hinter `waiting`, sie zaehlt die wartenden Verbindungen.

**9. Pruef die Frist mit derselben Sperre.** Starte die Anwendung mit einer Frist von 300 Millisekunden je Anfrage und
storniere, waehrend `ship` die Sperre haelt. Erwarte 503, danach meldet `waiting` keine wartende Verbindung mehr.

**10. Pruef eine Migration, die Zeilen aendert, mit `postgrestest.NewAt`.** Es migriert eine leere Datenbank bis zu
einem Stand, `postgres.MigrateTo` geht weiter (`tests` 18 in `software-engineering`). Der Test liegt neben
`migrate.go`, denn nur dort darf er `pgx` nutzen:

```go
func TestMigration3_FillsTheDeliveryAddress(t *testing.T) {
	t.Parallel()
	url := postgrestest.NewAt(t, 2)
	db, err := pgx.Connect(t.Context(), url)
	require.NoError(t, err)
	t.Cleanup(func() { _ = db.Close(context.Background()) })
	_, err = db.Exec(t.Context(), `
		SELECT set_config('shop.actor', 'test', false);
		INSERT INTO sales.customer_order (address) VALUES ('Lindenweg 4')`)
	require.NoError(t, err)

	require.NoError(t, postgres.MigrateTo(
		t.Context(),
		url,
		3,
	))
```

Danach liest er `delivery_address`. Nimm SQL-Text statt Jet, denn `gen/` kennt nur den neuesten Stand.
