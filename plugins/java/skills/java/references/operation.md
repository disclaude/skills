# Ein Vorgang von der Route bis zur Datenbank

„Kunde storniert eine Bestellung“ in `acme/shop`. Ein Fachgebiet ist ein Paket, jede Schicht darin eine Klasse:

```
shop/                Application (Start), Settings, Versioned (Kopf einer Zeile)
shop/api/            Eingang: HttpServer (Routen), OrderEndpoints, Answers, Json
shop/order/          CustomerOrderAccess (Zugang) · CancelOrderUsecase (Vorgang) · CancelResult (Ausgaenge)
                     CancellationRules (Fachregel) · Order (Typ) · OrderRepository · OrderModule (Zusammenbau)
shop/product/        anderes Fachgebiet, gleich aufgebaut, ebenso shop/stock/
shop/database/       Verbindung, Transaktion
shop/generated/      von jOOQ erzeugt
```

Unterpakete wie `usecase/`, `database/` oder `api/` im Fachgebiet gibt es nicht: Sie zwingen alles auf `public`, und der
Compiler haelt niemanden mehr vom Vorgang fern. Wird ein Fachgebiet zu gross, teil es fachlich, etwa `complaint` aus
`order` heraus. Es bekommt dabei ein eigenes Schema, hier `service` (`database` 1 in `software-engineering`).

## Ausgaenge und Fachregel

```java
public sealed interface CancelResult {

    record Cancelled(Order order) implements CancelResult {
    }

    record NotAllowed() implements CancelResult {
    }

    record AlreadyShipped() implements CancelResult {
    }
```

Dazu `NotFound` und `AlreadyCancelled`.

```java
final class CancellationRules {

    static Optional<CancelResult> refusal(final Order order) {
        return switch (order.status()) {
            case Open -> Optional.empty();
            case Shipped -> Optional.of(new CancelResult.AlreadyShipped());
            case Cancelled -> Optional.of(new CancelResult.AlreadyCancelled());
        };
    }
```

`Order` ist ein `record`. Eine Aenderung ist eine Methode, die eine Kopie baut: `order.cancelled()`.

## Kopf einer Zeile

Bestellungen aendern Kunde und Mitarbeiter, also hat ihre Tabelle einen Kopf. Fachtyp und Antworttyp tragen ihn beide
als Komponente [`Versioned`](../templates/src/main/java/example/acme/shop/Versioned.java):

```java
public record Order(
        Versioned versioned,
        CustomerId customer,
        OrderStatus status,
        Optional<String> reference,
        String address
) {

    public OrderId id() {
        return new OrderId(versioned.id());
    }

    /** Asks the rule of the use case, for the button in the browser. */
    public boolean canCancel() {
        return CancellationRules.refusal(this).isEmpty();
    }
```

```java
record OrderAnswer(
        @JsonUnwrapped Versioned versioned,
        String status,
        boolean canCancel,
        Optional<String> reference
) {
```

- Der Fachtyp traegt ihn, weil der Vorgang die Version vergleicht. `id()` gibt die Kennung mit eigenem Typ heraus.
- Eine Kopie wie `cancelled()` reicht ihn unveraendert weiter. Den neuen Stand liefert erst `save`.
- Eine Anfrage traegt ihn nie, sie nennt nur `version`, siehe [pitfalls](pitfalls.md).
- Hat die Tabelle keinen Kopf, nennt der Fachtyp seine `id` selbst.

## Vorgang

```java
final class CancelOrderUsecase {

    private final Transactions _transactions;
    private final OrderRepository _orders;
    private final ReleaseStockUsecase _releaseStock;

    CancelResult execute(final OrderId id, final Actor actor) {
        return _transactions.run(actor, () -> {
            final var order = _orders.lock(id);
            if (order.isEmpty()) {
                return new CancelResult.NotFound();
            }
            final var refusal = CancellationRules.refusal(order.get());
            if (refusal.isPresent()) {
                return refusal.get();
            }
            _releaseStock.execute(id.value(), actor);
            return new CancelResult.Cancelled(_orders.save(order.get().cancelled()));
        });
    }
```

- **Nur eine Exception rollt zurueck.** Steht eine Ablehnung erst nach dem ersten Schreiben fest, wirf sie im Vorgang
  und fang sie ausserhalb von `run`, siehe Constraint in [database](database.md).
- `ReleaseStockUsecase` ist `public`, weil ein fremdes Fachgebiet ihn braucht. Sein Konstruktor ist es nicht. Dass kein
  Eingang ihn aufruft, prueft ArchUnit.
- Stornieren ueberschreibt nichts, was der Kunde gesehen haben muss. `ChangeReferenceUsecase` dagegen bekommt
  `final long seen` und gibt nach `lock` bei `order.get().versioned().version() != seen` den Ausgang
  `ChangedMeanwhile` zurueck.
- `actor` steht hier, weil Kunde und Mitarbeiter die Bestellung aendern.

## Anlegen mit einer Kennung aus dem Browser

Nach `transactions` 10 und `security` 9 in `software-engineering`. `NewOrder` ist die bereinigte Eingabe:

```java
/** What the customer sent, cleaned up. Two attempts are the same one if they are equal. */
record NewOrder(
        OrderId id,
        CustomerId customer,
        String address
) {

    static NewOrder of(final Order stored) {
        return new NewOrder(
                stored.id(),
                stored.customer(),
                stored.address()
        );
    }
}
```

```java
// PlaceOrderUsecase
    PlaceResult execute(final NewOrder wanted, final Actor actor) {
        return _transactions.run(actor, () -> {
            if (_orders.find(wanted.id()).isEmpty() && _orders.insert(wanted)) {
                _outbox.add(wanted.id(), "order-placed");
            }
            return _orders.find(wanted.id())
                    .filter(stored -> NewOrder.of(stored).equals(wanted))
                    .<PlaceResult>map(PlaceResult.Placed::new)
                    .orElseGet(PlaceResult.IdTaken::new);
        });
    }
```

```java
// OrderRepository
    /** False if the id is taken. Waits for a simultaneous attempt to end. */
    boolean insert(final NewOrder order) {
        return _database.write()
                .insertInto(CUSTOMER_ORDER)
                .set(CUSTOMER_ORDER.ID, order.id().value())
                .set(CUSTOMER_ORDER.CUSTOMER_ID, order.customer().value())
                .set(CUSTOMER_ORDER.ADDRESS, order.address())
                .onConflict(CUSTOMER_ORDER.ID)
                .doNothing()
                .execute() == 1;
    }
```

- `equals` des `record` vergleicht Besitzer und Inhalt zusammen. Ein neues Feld in `NewOrder` vergleicht es von selbst
  mit.
- Kann eine Fachregel ablehnen, steht sie zwischen `find` und `insert`.
- Der gleichzeitige Versuch hat gespeichert, wenn `insert` `false` liefert. Das zweite `find` sieht seine Zeile, weil
  PostgreSQL ohne andere Angabe je Befehl neu liest (`READ COMMITTED`).

Die Kennung ist in der Anfrage ein `Optional<String>`. Als `UUID` meldet Jackson eine kaputte ohne Feld. `OrderId` liest
sie strenger als eine Kennung im Pfad:

```java
    /** For an order that the browser names: only UUIDv7 keeps the index in order. */
    public static Optional<OrderId> parseNew(final String text) {
        return parse(text).filter(id -> id.value().version() == 7 && id.value().variant() == 2);
    }
```

```java
// Answers
            case PlaceResult.Placed(final var order) -> Answer.created(OrderAnswer.of(order));
            // The same text for a foreign order and for other content.
            case PlaceResult.IdTaken() -> Answer.refused(
                    409,
                    "Die Bestellung ließ sich nicht anlegen. Sieh nach, ob sie schon in deiner Liste steht."
            );
```

## Zugang

```java
public final class CustomerOrderAccess {

    public OrderPage list(final CustomerId customer, final Optional<OrderId> from) {
        return _orders.ofCustomer(customer, from);
    }

    public CancelResult cancel(final CustomerId customer, final OrderId id) {
        final var owner = _orders.customerOf(id);
        if (owner.isEmpty()) {
            return new CancelResult.NotFound();
        }
        if (!owner.get().equals(customer)) {
            return new CancelResult.NotAllowed();
        }
        return _cancelOrder.execute(id, Actor.customer(customer.value()));
    }
```

Mitarbeiter bekommen `StaffOrderAccess`, Jobs `SystemOrderAccess`. Eine Basisklasse fuer Anfragen mit Sitzung und
Person gibt es nicht.

## Lesen aus einem anderen Fachgebiet

Die Liste der Bestellungen zeigt Produktnamen. Dafuer hat `product` eine Klasse mit der Endung `Lookup`:

```java
/** For other areas; their access has checked who may see the answer. */
public final class ProductNameLookup {

    private final ProductRepository _products;

    ProductNameLookup(final ProductRepository products) {
        _products = products;
    }

    public ImmutableMap<ProductId, String> namesOf(final ImmutableSet<ProductId> ids) {
        return _products.namesOf(ids);
    }
}
```

- Sie ist `public`, ihr Konstruktor nicht. `ProductModule` gibt sie an `OrderModule` weiter wie `StockModule`
  den `ReleaseStockUsecase`.
- Dass kein Eingang sie aufruft, prueft ArchUnit an der Endung.
- In einem Vorgang liest sie von selbst in der offenen Transaktion, denn `Database.read()` nimmt sie.

## Repository

```java
/** Locks the order first, then what belongs to it. */
final class OrderRepository {

    private static final int PAGE = 100;

    OrderPage ofCustomer(final CustomerId customer, final Optional<OrderId> from) {
        final var rows = _database.read()
                .selectFrom(CUSTOMER_ORDER)
                .where(CUSTOMER_ORDER.CUSTOMER_ID.eq(customer.value()))
                .and(from.map(id -> CUSTOMER_ORDER.ID.ge(id.value())).orElse(DSL.noCondition()))
                .orderBy(CUSTOMER_ORDER.ID)
                .limit(PAGE + 1)
                .fetch(OrderRepository::orderOf);
        final var orders = Lists.immutable.ofAll(rows);
        return new OrderPage(
                orders.take(PAGE),
                orders.size() > PAGE ? Optional.of(orders.getLast().id()) : Optional.empty()
        );
    }

    Optional<Order> lock(final OrderId id) {
        return _database.write()
                .selectFrom(CUSTOMER_ORDER)
                .where(CUSTOMER_ORDER.ID.eq(id.value()))
                .forUpdate()
                .fetchOptional(OrderRepository::orderOf);
    }
```

- Es ist eine Klasse und heisst nicht nach der Technik, also nicht `OrderRepositoryJooq`. Fuer den abgesprochenen
  Ersatz im Test siehe [tests](tests.md).
- Nur die private Methode `orderOf` macht aus der Zeile eine `Order`, `versionedOf` daneben ihren Kopf. Kein Konstruktor
  nimmt eine Zeile, auch der von `Versioned` nicht.
- `save` endet mit `.returning().fetchSingle(OrderRepository::orderOf)` und liefert so Version und Zeiten vom Trigger.
- Datenbank-Enum und Fach-Enum uebersetzt ein `switch` ohne `default`. Ein neuer Wert bricht den Build.

## Zusammenbau

```java
/** Builds the package; everything it does not expose stays invisible outside. */
public record OrderModule(CustomerOrderAccess customers) {

    public static OrderModule create(
            final Database database,
            final Transactions transactions,
            final ProductModule products,
            final StockModule stock
    ) {
```

[`Application`](../templates/src/main/java/example/acme/shop/Application.java) ruft die `create`-Methoden in der
Reihenfolge der Abhaengigkeiten auf und gibt dem `HttpServer` die Zugaenge.

## Eingang

```java
// OrderEndpoints
    record ChangeReferenceRequest(Optional<Long> version, Optional<String> reference) {
    }

    Answer cancel(final Context context, final CustomerId customer) {
        return Answers.of(_orders.cancel(customer, idOf(context.pathParam("id"))));
    }

    private static OrderId idOf(final String text) {
        return OrderId.parse(text)
                .orElseThrow(() -> new InvalidInput("id", "Die Kennung ist ungültig."));
    }
```

Einen Inhalt liest `Json.read(context, ChangeReferenceRequest.class)`. Jedes Feld der Anfrage ist `Optional`, der
Endpunkt macht Fachtypen daraus, sammelt alle Fehler und wirft einmal `InvalidInput`.
In einer Liste nennt der Fehler die Zeile: `"items[" + i + "].quantity"`.

In [`HttpServer`](../templates/src/main/java/example/acme/shop/api/HttpServer.java) kommen je Art von Nutzer
ein Adapter und je Endpunkt eine Route dazu:

```java
// HttpServer
    @FunctionalInterface
    interface CustomerHandler {
        Answer answer(Context context, CustomerId customer);
    }

        routes.get("/healthz", open(_ -> Answer.ok("ok")));
        routes.get("/healthz/full", open(_ -> _health.check()));
        routes.get("/orders", customer(_orders::list));
        routes.post("/orders", customer(_orders::place));
        routes.post("/orders/{id}/cancel", customer(_orders::cancel));
        routes.put("/orders/{id}/reference", customer(_orders::changeReference));

    private Handler customer(final CustomerHandler handler) {
        return context -> handler.answer(context, _sessions.customerOf(context)).send(context);
    }
```

`_sessions.customerOf` meldet den Kunden an und wirft ohne Sitzung `UnauthorizedResponse` von Javalin.
Den Kopf `App-Version` (`interface` 14) setzt ein `before` vor `refuseOtherSites`. Was Jetty selbst ablehnt, erreicht
kein `before` und bekommt ihn in `refuseUnreadable`.

Was `/healthz` und `/healthz/full` pruefen, steht in `operations` 13. Hinter `/healthz/full` steht
[`Health`](../templates/src/main/java/example/acme/shop/api/Health.java):

- `Database.check` meldet sich mit einer eigenen Verbindung an, Frist zwei Sekunden. Der Pool gibt bei haengender
  Datenbank erst nach fuenf auf, denn `statement_timeout` zaehlt nur der Server.
- Ueberfaellige Jobs (`operations` 12) kommen mit dem ersten Job in `Health.examine` hinter die Datenbank: ein zweites
  `Runnable` im Konstruktor, das `Application` mit dem Zugang der Jobs verbindet. Es wirft mit dem Namen des Jobs, der
  steht dann im Log und nicht in der Antwort.

Meldet sich ein fremder Dienst (`external-services` 12), bekommt seine Route einen eigenen Adapter wie `signed(…)`. Er
nimmt `context.bodyAsBytes()` und vergleicht die Signatur mit `MessageDigest.isEqual`, bevor `Json.read` den Inhalt
liest. Ein neu geschriebenes JSON hat andere Leerzeichen, und die Signatur passt nie.

## Fehler

[`Answers`](../templates/src/main/java/example/acme/shop/api/Answers.java) ist die einzige Stelle, die einen
Status kennt. Je Vorgang kommt eine Methode dazu:

```java
// Answers
    static Answer of(final CancelResult result) {
        return switch (result) {
            case CancelResult.Cancelled(final var order) -> Answer.ok(OrderAnswer.of(order));
            case CancelResult.NotFound() -> Answer.refused(404, NO_ORDER);
            case CancelResult.NotAllowed() -> Answer.refused(403, FOREIGN_ORDER);
            case CancelResult.AlreadyShipped() -> Answer.refused(409, "Die Bestellung ist schon versandt.");
            case CancelResult.AlreadyCancelled() -> Answer.refused(409, "Die Bestellung ist schon storniert.");
        };
    }
```

Nur eine veraltete Version bekommt einen Code, siehe `interface` 7 in `software-engineering`:

```java
// Answers
            case ChangeReferenceResult.ChangedMeanwhile() ->
                    Answer.versionConflict("Die Bestellung wurde inzwischen geändert.");
```

Die Antwort ist `{"errors":[{"field":null,"message":"…"}],"code":"version_conflict"}`.

- Ein neuer Ausgang uebersetzt erst, wenn er hier einen Status hat. Was der Vorgang anlegt, wird `Answer.created` (201).
- Nur die beiden mitgelieferten Methoden haben ein `default`, denn Exceptions und Zahlen sind nicht abgeschlossen. Sie
  geben auch dem, was Javalin oder Jetty ablehnt, einen fertigen Text.
- `HttpServer.refuse` loggt ab Status 500 die Ursache, `Health` die eigene. Sonst loggt niemand einen Fehler. Nur 500
  geht dazu als Meldung raus (`operations` 11), 503 ist ein bekannter Fehler.
- `getMessage()` ist fuers Log. An den Client geht nur der Text aus `Answers`.
