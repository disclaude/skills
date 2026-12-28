# Ein Vorgang von der Route bis zur Datenbank

„Kunde storniert eine Bestellung“ in `acme/shop`. Ein Fachgebiet ist ein Paket, jede Schicht darin eine Datei:

```
cmd/shop/            Start, Konfiguration
internal/api/        Eingang: routes.go, orders.go, answer.go
internal/order/      access.go (Zugang) · orders.go (Vorgang) · order.go (Typ, Fachregel) · repository.go
internal/stock/      anderes Fachgebiet, gleich aufgebaut
internal/header/     Versioned, der Kopf einer Zeile
internal/postgres/   Verbindung, Transaktion, migrations/
gen/                 von Jet erzeugt
```

Ein Paket `usecase`, `repositories`, `models` oder `shared` gibt es nicht.

## Fachregel

```go
// internal/order/order.go, dazu ErrNotFound und die uebrigen Ausgaenge
var (
	ErrNotAllowed       = errors.New("order of another customer")
	ErrAlreadyShipped   = errors.New("order already shipped")
	ErrAlreadyCancelled = errors.New("order already cancelled")
	ErrChangedMeanwhile = errors.New("order changed meanwhile")
)

// Order is built by the repository only; a change is a copy.
type Order struct {
	header.Versioned
	customer customer.ID
	status   Status
}

// ID hides the plain UUID of Versioned.
func (o Order) ID() ID { return ID{value: o.Versioned.ID} }

func (o Order) cancelled() (Order, error) {
	switch o.status {
	case Shipped:
		return Order{}, ErrAlreadyShipped
	case Cancelled:
		return Order{}, ErrAlreadyCancelled
	case Open:
		o.status = Cancelled
		return o, nil
	}
	return Order{}, fmt.Errorf("unknown status %q", o.status)
}
```

`o` ist schon die Kopie, weil die Methode am Wert haengt. Enthaelt der Typ eine Liste, kopier sie mit `slices.Clone`,
sonst teilen sich beide den Speicher.

`Versioned` ist fuer alle Fachgebiete dasselbe struct. Ein Typ ohne Kopf bettet es nicht ein:

```go
// internal/header/header.go

// Versioned is filled by a repository only; the trigger keeps all but the ID.
type Versioned struct {
	ID        uuid.UUID `json:"id"`
	Version   int64     `json:"version"`
	CreatedAt time.Time `json:"createdAt"`
	UpdatedAt time.Time `json:"updatedAt"`
	CreatedBy string    `json:"createdBy"`
	UpdatedBy string    `json:"updatedBy"`
}
```

## Vorgang

```go
// internal/order/orders.go
type Orders struct {
	db    *postgres.DB
	rows  repository
	stock *stock.Stock
}

func (o *Orders) cancel(
	ctx context.Context,
	actor postgres.Actor,
	id ID,
) (Order, error) {
	var saved Order
	change := func(tx postgres.Tx) error {
		current, err := o.rows.lock(
			ctx,
			tx,
			id,
		)
		if err != nil {
			return err
		}
		cancelled, err := current.cancelled()
		if err != nil {
			return err
		}
		if err := o.stock.Release(
			ctx,
			tx,
			id.value,
		); err != nil {
			return err
		}
		saved, err = o.rows.save(
			ctx,
			tx,
			cancelled,
		)
		return err
	}
	if err := o.db.Write(
		ctx,
		actor,
		change,
	); err != nil {
		return Order{}, fmt.Errorf("cancel order: %w", err)
	}
	return saved, nil
}
```

- Stornieren ueberschreibt nichts, was der Kunde gesehen haben muss, also genuegen Sperre und Fachregel. `changeAddress`
  dagegen bekommt `seen int64` und gibt nach `lock` bei `current.Version != seen` `ErrChangedMeanwhile` zurueck.
- `actor` steht hier, weil Kunde und Mitarbeiter die Bestellung aendern, siehe [database](database.md).
- Der Vorgang ist kleingeschrieben. Ein Eingang kann ihn nicht aufrufen, der Compiler prueft es.
- `stock.Release` ist gross, verlangt aber `tx`. Die gibt nur `Write` heraus, also ruft es nur ein Vorgang auf.
- `repository` ist kleingeschrieben und kein Interface. Ein fremdes Fachgebiet kommt nicht heran.

## Anlegen mit einer Kennung aus dem Browser

Nach `transactions` 10 und `security` 9 in `software-engineering`. `placement` ist die bereinigte Eingabe:

```go
// internal/order/order.go
// placement is what the customer sent, cleaned up; equal ones are the same attempt.
type placement struct {
	id       ID
	customer customer.ID
	address  string
}

func (o Order) placement() placement {
	return placement{id: o.ID(), customer: o.customer, address: o.address}
}
```

```go
// internal/order/orders.go
func (o *Orders) place(
	ctx context.Context,
	actor postgres.Actor,
	wanted placement,
) (Order, error) {
	var stored Order
	change := func(tx postgres.Tx) error {
		_, err := o.rows.find(
			ctx,
			tx,
			wanted.id,
		)
		if errors.Is(err, ErrNotFound) {
			err = o.insert(
				ctx,
				tx,
				wanted,
			)
		}
		if err != nil {
			return err
		}
		stored, err = o.rows.find(
			ctx,
			tx,
			wanted.id,
		)
		if err == nil && stored.placement() != wanted {
			return ErrIDTaken
		}
		return err
	}
	if err := o.db.Write(
		ctx,
		actor,
		change,
	); err != nil {
		return Order{}, fmt.Errorf("place order: %w", err)
	}
	return stored, nil
}
```

```go
// internal/order/repository.go
// insert reports false if the ID is taken; it waits for a simultaneous attempt to end.
func (repository) insert(
	ctx context.Context,
	tx postgres.Tx,
	wanted placement,
) (bool, error) {
	result, err := orders.
		INSERT(orders.ID, orders.CustomerID, orders.Status, orders.Address).
		VALUES(wanted.id.value, wanted.customer.UUID(), string(Open), wanted.address).
		ON_CONFLICT(orders.ID).DO_NOTHING().
		ExecContext(ctx, tx)
	if err != nil {
		return false, fmt.Errorf("insert order: %w", err)
	}
	added, err := result.RowsAffected()
	return added == 1, err
}
```

- `o.insert` ruft `rows.insert` auf und schreibt nur bei `true` die Mail in die Ausgangstabelle.
- `!=` vergleicht Besitzer und Inhalt zusammen. Ein neues Feld in `placement` vergleicht es von selbst mit. Traegt es
  eine Liste, uebersetzt der Vergleich nicht mehr, dann nimm dafuer `slices.Equal`.
- Kann eine Fachregel ablehnen, steht sie vor `o.insert`.
- Der gleichzeitige Versuch hat gespeichert, wenn `rows.insert` `false` liefert. Das zweite `find` sieht seine Zeile,
  weil PostgreSQL ohne andere Angabe je Befehl neu liest (`READ COMMITTED`).

Der Eingang liest die Kennung strenger als eine im Pfad:

```go
// internal/order/order.go
// ParseNewID reads the ID that the browser gave a new order: only UUIDv7 keeps the index in order.
func ParseNewID(text string) (ID, error) {
	id, err := ParseID(text)
	if err != nil || id.value.Version() != 7 || id.value.Variant() != uuid.RFC4122 {
		return ID{}, ErrUnreadableID
	}
	return id, nil
}
```

## Zugang

```go
// internal/order/access.go
type CustomerAccess struct {
	orders   *Orders
	customer customer.ID
}

func (o *Orders) ForCustomer(id customer.ID) CustomerAccess {
	return CustomerAccess{orders: o, customer: id}
}

func (a CustomerAccess) Cancel(ctx context.Context, id ID) (Order, error) {
	owner, err := a.orders.rows.customerOf(
		ctx,
		a.orders.db,
		id,
	)
	if err != nil {
		return Order{}, err
	}
	if owner != a.customer {
		return Order{}, ErrNotAllowed
	}
	return a.orders.cancel(
		ctx,
		postgres.Customer(a.customer.String()),
		id,
	)
}
```

Einfaches Lesen wie `CustomerAccess.List` ruft direkt `rows.ofCustomer` auf. Das liest 101 Zeilen, gibt 100 heraus und
bei einer mehr die Kennung, nach der die naechste Seite beginnt. Mitarbeiter bekommen `StaffAccess`, Jobs
`SystemAccess`. Einen Parameter mit IP, Rolle und Sitzung fuer jede Methode gibt es nicht.

## Lesen aus einem anderen Fachgebiet

Die Liste der Bestellungen zeigt Produktnamen aus `stock`. Dafuer hat `stock` eine Lesefunktion:

```go
// internal/postgres/postgres.go

// Reader is the connection or an open transaction.
type Reader = qrm.Queryable
```

```go
// internal/stock/stock.go

// ProductNames is for other areas; their access has checked who may see the answer.
func (s *Stock) ProductNames(
	ctx context.Context,
	db postgres.Reader,
	ids []ProductID,
) (map[ProductID]string, error) {
	return s.rows.productNames(
		ctx,
		db,
		ids,
	)
}
```

- Der Zugang gibt `a.orders.db` mit, ein Vorgang sein `tx`.
- Ein Eingang hat keins von beiden, und `depguard` verbietet ihm `internal/postgres`. Nur ein `nil` an dieser Stelle
  uebersetzt, das findet das Review.

## Repository

```go
// internal/order/repository.go
var orders = table.CustomerOrder

// repository locks the order first, then what belongs to it.
type repository struct{}

func (repository) lock(
	ctx context.Context,
	tx postgres.Tx,
	id ID,
) (Order, error) {
	statement := jet.SELECT(orders.AllColumns).
		FROM(orders).
		WHERE(orders.ID.EQ(jet.UUID(id.value))).
		FOR(jet.UPDATE())
	return one(
		ctx,
		tx,
		statement,
	)
}

func one(
	ctx context.Context,
	db qrm.Queryable,
	statement jet.Statement,
) (Order, error) {
	var row model.CustomerOrder
	err := statement.QueryContext(
		ctx,
		db,
		&row,
	)
	switch {
	case errors.Is(err, qrm.ErrNoRows):
		return Order{}, ErrNotFound
	case err != nil:
		return Order{}, fmt.Errorf("query order: %w", err)
	}
	return orderOf(row), nil
}
```

Schreibende Methoden verlangen `postgres.Tx`, lesende nehmen `qrm.Queryable`. `save` endet mit
`RETURNING(orders.AllColumns)` und liefert so Version und Zeiten, die der Trigger gesetzt hat.
Nur `orderOf` baut aus der Zeile eine `Order` und befuellt dabei `Versioned`.

## Eingang

```go
// internal/api/orders.go
func (a *api) cancelOrder(
	w http.ResponseWriter,
	r *http.Request,
	who customer.ID,
) error {
	id, err := order.ParseID(chi.URLParam(r, "id"))
	if err != nil {
		return err
	}
	cancelled, err := a.orders.ForCustomer(who).Cancel(r.Context(), id)
	if err != nil {
		return err
	}
	return answerJSON(
		w,
		http.StatusOK,
		orderAnswerOf(cancelled),
	)
}
```

Die Antwort bettet `Versioned` ohne Tag ein, so stehen die sechs Felder im JSON flach:

```go
type orderAnswer struct {
	header.Versioned
	Status    order.Status `json:"status"`
	CanCancel bool         `json:"canCancel"`
}
```

`canCancel` fragt dieselbe Fachregel wie der Vorgang (`interface` 10), `orderAnswerOf` ruft dafuer `Order.CanCancel`:

```go
// CanCancel reports whether the order may be cancelled, for the button in the browser.
func (o Order) CanCancel() bool {
	_, err := o.cancelled()
	return err == nil
}
```

Hat die Anfrage einen Inhalt, liest und prueft ihn eine eigene Funktion vor dem Aufruf, siehe JSON in
[pitfalls](pitfalls.md). Alle Routen stehen in einer
Datei. Ein Handler gibt seinen Fehler zurueck und passt nur ueber einen Adapter in den Router. Der sagt, wer die Route
nutzen darf:

```go
// internal/api/routes.go
r.Use(a.sameSite())
r.Get("/healthz", a.public(a.healthy))
r.Get("/healthz/full", a.public(a.complete))
r.Post("/orders", a.customer(a.placeOrder))
r.Post("/orders/{id}/cancel", a.customer(a.cancelOrder))
```

`customer` meldet den Kunden an und reicht ihn als drittes Argument weiter, ohne Sitzung gibt es `errSignedOut`.
`public` ruft nur auf. Beide geben Fehler und Panic an `refuse` und begrenzen die Anfrage mit `context.WithTimeout` auf
sechs Sekunden: Der Browser gibt nach acht auf und saehe sonst den Text zu 503 nicht. `WriteTimeout` ist laenger, sonst
kommt die Antwort nicht mehr hinaus.
Nimmt eine Route eine Datei an, beginnen die sechs Sekunden erst nach dem Lesen des Inhalts (`transactions` 7), und
`http.NewResponseController(w)` schiebt fuer sie die Fristen aus `ReadTimeout` und `WriteTimeout` hinaus.
Was `healthy` und `complete` pruefen, steht in `operations` 13, `sameSite` in [security](security.md).
Den Kopf `App-Version` (`interface` 14) setzt eine eigene Middleware vor `sameSite` mit
`w.Header().Set("App-Version", version)`, bevor sie weiterreicht. So tragen ihn auch 403, 404 und 500.

Meldet sich ein fremder Dienst (`external-services` 12), bekommt seine Route einen dritten Adapter wie `a.signed(…)`.
Er liest den Inhalt mit `io.ReadAll(http.MaxBytesReader(…))` und vergleicht die Signatur mit `hmac.Equal`, bevor jemand
JSON daraus liest. Ein neu geschriebenes JSON hat andere Leerzeichen, und die Signatur passt nie.

## Fehler

```go
// internal/api/answer.go
var refusals = []struct {
	err    error
	status int
	field  string
	text   string
	code   string
}{
	{errNoVersion, http.StatusBadRequest, "version", "Die Version fehlt.", ""},
	{order.ErrUnreadableID, http.StatusBadRequest, "id", "Die Kennung ist ungültig.", ""},
	{
		order.ErrIDTaken, http.StatusConflict, "",
		"Die Bestellung ließ sich nicht anlegen. Sieh nach, ob sie schon in deiner Liste steht.", "",
	},
	{order.ErrNotAllowed, http.StatusForbidden, "", "Diese Bestellung gehört nicht zu deinem Konto.", ""},
	{order.ErrAlreadyShipped, http.StatusConflict, "", "Die Bestellung ist schon versandt.", ""},
	{order.ErrAlreadyCancelled, http.StatusConflict, "", "Die Bestellung ist schon storniert.", ""},
	{order.ErrChangedMeanwhile, http.StatusConflict, "", "Die Bestellung wurde inzwischen geändert.", "version_conflict"},
	{context.DeadlineExceeded, http.StatusServiceUnavailable, "", "Das hat zu lange gedauert. Bitte versuch es noch einmal.", ""},
}

type problem struct {
	Field   *string `json:"field"`
	Message string  `json:"message"`
}

type problems struct {
	Errors []problem `json:"errors"`
	Code   string    `json:"code,omitempty"`
}

func answerJSON(
	w http.ResponseWriter,
	status int,
	answer any,
) error {
	body, err := json.Marshal(answer)
	if err != nil {
		return fmt.Errorf("encode answer: %w", err)
	}
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	if _, err := w.Write(body); err != nil {
		return fmt.Errorf("%w: %w", errNotSent, err)
	}
	return nil
}
```

- `refuse` sucht mit `errors.Is` in dieser Tabelle. Findet es nichts, antwortet es mit 500 und Kennung. Ab Status 500
  loggt es die Ursache. Nur 500 geht dazu als Meldung raus (`operations` 11), 503 ist ein bekannter Fehler. Kein Handler
  kennt einen Status fuer Fehler.
- Nur die veraltete Version hat einen `code`, siehe `interface` 7 in `software-engineering`.
- Bei `errNotSent` ist der Status schon hinaus: `refuse` loggt nur und antwortet nicht noch einmal.
- `ErrAlreadyShipped` ist klein, englisch und fuers Log. Gib nie `err.Error()` an den Client, der Text steht in der
  Tabelle.
- Verpack mit `%w` und dem, was du vorhattest. Vergleich mit `errors.Is`, nie mit `==`.
- Pruefst du mehrere Felder, sammle mit `errors.Join`. `refuse` macht aus jedem bekannten Fehler einen Eintrag.
- In einer Liste traegt der Fehler seinen Pfad selbst, etwa `fmt.Sprintf("items[%d].quantity", i)`, in einem Typ mit
  `path` und `Unwrap`. `refuse` liest ihn mit `errors.AsType` und nimmt ihn statt `field` aus der Tabelle.
