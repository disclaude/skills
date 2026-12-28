# Schichten im Backend

| Schicht | Aufgabe | Beispiel |
|---|---|---|
| Eingang | uebersetzt HTTP, Job oder Nachricht | `POST /orders/{id}/cancel` |
| Zugang | klaert die Berechtigung, je Art von Nutzer einer | `CustomerOrderAccess` |
| Vorgang | wendet Fachregeln an, oeffnet die Transaktion | `CancelOrderUsecase` |
| Fachregel | rechnet und entscheidet, reine Funktion | `CancellationRules` |
| Repository | liest und schreibt | `OrderRepository` |

```java
// CustomerOrderAccess
public CancelResult cancel(final CustomerId customer, final OrderId id) {
    final var owner = orders.customerOf(id);
    if (owner.isEmpty()) {
        return new CancelResult.NotFound();
    }
    if (!owner.get().equals(customer)) {
        return new CancelResult.NotAllowed();
    }
    return cancelOrder.execute(id, new Actor.Customer(customer));
}

// CancelOrderUsecase
public CancelResult execute(final OrderId id, final Actor actor) {
    return transactions.run(actor, () -> {
        final var order = orders.lock(id);
        final var refusal = CancellationRules.refusal(order);
        if (refusal.isPresent()) {
            return refusal.get();
        }
        orders.save(order.cancelledBy(actor));
        return new CancelResult.Cancelled();
    });
}
```

Stornieren braucht nur die Sperre, keine Version, siehe Regel 2 in [transactions](transactions.md).

„Architekturtest“ meint unten den Linter. Was er nicht sieht, prueft ab dem zweiten Fachgebiet ein eigener Test,
vorher das Review, siehe Regel 5 in [tests](tests.md).

**1. Lass den Eingang nur uebersetzen.** HTTP, Job und Nachricht fuehren zum selben Vorgang.
Beispiel: Der Handler liest die Kennung aus dem Pfad und gibt das Ergebnis weiter, den Status waehlt die Tabelle
aus Regel 5 in [interface](interface.md). Der naechtliche Job fuehrt ueber seinen Zugang zum selben Vorgang.
Pruefung: Architekturtest. Ein Eingang importiert kein Repository.

**2. Halte HTTP und SQL aus dem Vorgang heraus.**
Beispiel: Er gibt `AlreadyShipped` zurueck, keinen Statuscode.
Pruefung: Architekturtest auf die Importe.

**3. Schreib Fachregeln als reine Funktionen ohne Datenbank.**
Beispiel: `CancellationRules.refusal(order)` bekommt die geladene Bestellung und gibt `AlreadyShipped`,
`AlreadyCancelled` oder nichts zurueck. Bei nichts ist auch `canCancel` wahr.
Pruefung: Architekturtest auf die Importe.

**4. Bau einen Vorgang einmal und gib den Ausloeser als Eingabe mit.**
Beispiel: Kunde und Mitarbeiter stornieren ueber denselben `CancelOrderUsecase`, `actor` sagt, wer es war.
Pruefung: Review. Zwei Vorgaenge mit gleichem Ziel sind ein Befund.

**5. Klaere die Berechtigung im Zugang, nie im Eingang oder Repository.** Jeder Eingang geht ueber einen
Zugang, auch Job und Nachricht (Zugang des Systems). Einfaches Lesen geht vom Zugang direkt ans Repository.
Beispiel: „Eigene Bestellung“ prueft der Zugang, „noch nicht versandt“ der Vorgang, weil es fuer alle gilt.
Aendert sich die Berechtigung zwischen Pruefung und Transaktion, ist das hinnehmbar. Der Vorgang prueft sie nicht noch
einmal, es wirkt wie eine Anfrage kurz davor.
Beispiel: Ein Mitarbeiter verliert sein Recht, waehrend er storniert. Diese eine Bestellung wird noch storniert.
Pruefung: Architekturtest, dass ein Eingang nur Zugaenge aufruft. Darf ein Zugang nur eigene Daten zeigen
oder aendern, hat jede Methode dafuer, auch eine lesende, einen Test durch die Schnittstelle auf fremde Daten: Ein
einzelner Datensatz ergibt „nicht erlaubt“, eine Liste enthaelt nichts Fremdes. Der Test legt dafuer Daten eines zweiten
Kunden an, sonst prueft er nichts.

**6. Greif nur in Repositories auf Daten zu, auch fuer Mails und Jobs.**
Beispiel: Die Versandmail holt die Bestellung ueber `OrderRepository`.
Pruefung: Architekturtest. Nur Repositories importieren den Datenbankzugriff.

**7. Lass die Datenbankzeile im Repository enden und gib eigene Typen heraus.**
Beispiel: `OrderRepository.load` liefert `Order`, nicht `OrdersRecord`.
Pruefung: Architekturtest. Generierte Zeilentypen kommen ausserhalb der Repositories nicht vor.

**8. Nutze ein anderes Fachgebiet nur ueber dessen Vorgaenge und benannte Lesefunktionen, nie im Kreis.**
Beispiel: `order` ruft `reserveStock` aus `stock` auf, nie `StockRepository`. `stock` kennt `order` nicht.
Eine Lesefunktion gibt eigene Typen heraus. Fuer Listen nimmt sie viele Kennungen auf einmal, nie ein Aufruf je Zeile.
Die Berechtigung klaert weiter der Zugang des aufrufenden Fachgebiets, ein Eingang ruft sie nie auf.
Beispiel: Die Liste der Bestellungen holt die Produktnamen mit `productNames(ids)` aus `product`. `complaint` fragt
`order`, ob die Bestellung geliefert ist, und liest `sales` nie selbst.
Ein Join ueber Tabellen eines anderen Fachgebiets ist verboten. Ein Fremdschluessel dorthin bleibt Pflicht, siehe
Regel 4 in [database](database.md).
Pruefung: Architekturtest auf Kreise und auf fremde Repositories. Einen Join auf fremde Tabellen findet er, wo
Tabellen generierter Code sind, sonst das Review.

**9. Fuehre ein Interface nur bei einer zweiten Umsetzung, an einer Aussengrenze oder fuer einen abgesprochenen
Ersatz im Test ein.** Die Absprache regelt Regel 14 in [tests](tests.md).
Beispiel: `PaymentProvider` ist ein Interface, `OrderRepository` eine Klasse.
Pruefung: Review. Ein Interface mit einer Umsetzung faellt weg, wenn es weder an einer Aussengrenze steht noch eine
Decision den Ersatz im Test begruendet.
