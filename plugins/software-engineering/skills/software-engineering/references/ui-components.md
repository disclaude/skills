# Oberflaeche: Ebenen und Anzeige-Typen

| Ebene | Aufgabe | Beispiel |
|---|---|---|
| Container | laedt, speichert, navigiert | `OrdersArea` |
| Seite | ordnet an | `OrdersPage` |
| Baustein | zeigt einen Inhalt, meldet eine Aktion | `OrderRow` |
| Teile | je ein Stueck davon | `Meta`, `Actions`, `Closed` |
| Fachliches Feld | zeigt oder liest einen Wert nach seiner Bedeutung | `CountryField`, `MoneyField` |
| Grundbaustein | ein Bedienelement ohne Fachgebiet | `Button`, `PlainLink` |

Jede Ebene kennt nur die darunter, fachliche Felder und Grundbausteine duerfen alle darueber nutzen. „View“ meint alles
ausser dem Container, also alles, was nicht laedt. Wie du einen Baustein baust, steht in [ui-building](ui-building.md),
was fuer Grundbausteine gilt, dort in Regel 9. Fachliche Felder stehen in [ui-fields](ui-fields.md).

```ts
// order/order-row/model.ts, reine Funktion vom API-Typ zum Anzeige-Typ
export const toOrderRow = (order: Order, now: Date): OrderRowContent => ({
    id: order.id,
    title: `Bestellung ${order.number}`,
    href: orderPath(order.id),
    customer: order.customer.name,
    total: money(order.total),
    state: toState(order, now),
});

// im Container
const rows = orders.map(order => toOrderRow(order, now));
```

`orders.map(toOrderRow)` waere falsch: `map` uebergibt als zweites Argument den Index, nicht die Zeit. Bei `now: Date`
lehnt der Compiler das ab, bei `now: number` oder einem optionalen Parameter bleibt der Fehler still.

## Ebenen

**1. Lass nur den Container laden, schreiben und navigieren.** Eine groessere Seite darf mehrere haben, je
unabhaengigem Bereich einen.
Beispiel: Kopf und Verlauf einer Bestellung laden getrennt, also zwei Container.
Der Schnitt folgt dem Bereich, nicht dem Bildschirm.
Beispiel: Liste und Detail sind in der App auf dem Handy zwei Seiten, im breiten Fenster stehen sie nebeneinander. Die
beiden Container sind dieselben.
Pruefung: Architekturtest oder Linter. Eine View importiert weder Abfragen noch Router.

**2. Gib der Seite einen Zustand und lass sie ueber ein einziges `onAction` mit einer Union melden.** So reicht sie
keine zehn Callbacks durch. Zu den Namen siehe Regel 6 in [use-cases](use-cases.md), fuer Bausteine und Teile Regel 1 in
[ui-building](ui-building.md).
Beispiel: Die Zeile meldet `{ type: 'cancel' }`. Die Seite ergaenzt die Kennung und meldet
`onAction({ type: 'cancelOrder', id })`. Was danach geschieht, weiss nur der Container.
Pruefung: wie Regel 1 in [ui-building](ui-building.md).

**3. Schneide Ordner nach Fachgebiet und nenn sie wie im Backend.** Siehe Regel 2 in [use-cases](use-cases.md) und
Regel 1 in [naming](naming.md).
Beispiel: `order/` auf beiden Seiten, kein gemeinsamer Ordner `views/`.
Pruefung: Review.

**4. Pruef ab etwa 12 Feldern in `content`, ob eine Komponente zwei Dinge tut.** Zur Laenge der Datei siehe Regel 4 in
[naming](naming.md).
Beispiel: Der `content` der Bestellansicht hat 14 Felder fuer Kopf, Positionen und Rechnung. Jeder Abschnitt wird ein
eigener Baustein mit seinem `content`.
Pruefung: Review.

## Vom API-Typ zum Anzeige-Typ

**5. Uebersetz im Container mit einer reinen Funktion in `model.ts`, die View kennt den API-Typ nie.** Das gilt immer,
auch bei kleinen Views.
Beispiel: `toOrderRow(order, now)`. Aendert sich ein Feld der API, aendert sich nur diese Funktion.
Pruefung: Architekturtest oder Linter. Eine View importiert keinen API-Typ. Den Test der Funktion verlangt Regel 2 in
[tests](tests.md).

**6. Schreib Texte aus Daten fertig in den Anzeige-Typ, feste Woerter stehen beim Baustein.** Rohwerte gehen nicht an
die View.
Beispiel: `at: 'vor 5 Minuten'` kommt aus `model.ts`, „Noch keine Bestellungen“ steht im Baustein.
Betraege schreibt eine Funktion, nur sie kennt die Nachkommastellen, siehe Regel 6 in [ground-rules](ground-rules.md).
Beispiel: `money({ amount: 1999, currency: 'EUR' })` ergibt „19,99 €“.
Das Wort zu einem erlaubten Wert steht einmal bei der Liste der Werte, siehe Regel 7 in [ground-rules](ground-rules.md).
Der Baustein liest es dort.
Beispiel: „Storniert“ steht in der Zeile und im Filter. Beide nehmen es aus der Beschriftung neben `ORDER_STATUSES`.
Ab zwei Sprachen stehen die festen Woerter je Sprache in einer Datei. Eine Sprache ist die Vorlage.
Beispiel: `de.ts` ist die Vorlage. Fehlt „Noch keine Bestellungen“ in `en.ts`, uebersetzt der Code nicht.
Pruefung: Review. Eine View, die Datum oder Betrag formatiert, ist ein Befund. Ab zwei Sprachen meldet der Compiler
fehlende Woerter.

**7. Bilde Zustaende als Union ab, nicht als Sammlung von Booleans.** Siehe Regel 7 in [ground-rules](ground-rules.md).
Beispiel: `{ kind: 'open', shipsIn }` oder `{ kind: 'cancelled', at, reason }`, nie beides zugleich.
Pruefung: Der Compiler, wenn die View jeden Fall behandelt.

**8. Form nur um, Fachliches liefert das Backend.** Siehe Regeln 10 und 12 in [interface](interface.md).
Beispiel: Ob „Stornieren“ frei ist, steht in `canCancel`. `toOrderRow` leitet es nicht aus Status und Datum ab.
Der Baustein sperrt den Knopf damit nur, er laesst ihn nicht weg.
Pruefung: Review.

**9. Gib die aktuelle Zeit als Parameter hinein und halt Zeitzone und Zeitwoerter an einem Ort.** Sonst zeigen Server
und Browser Verschiedenes.
Beispiel: `ago(at, now)` steht in einer Datei mit der festen Zone. Keine andere Datei formatiert Zeiten.
Nennt die Bibliothek fuer Abfragen die Zeit des letzten Lesens, ist das die aktuelle Zeit. So passt „vor 5 Minuten“ zu
„Stand von 14:02“, und die Zeit erneuert sich mit jedem Lesen.
Beispiel: Der Container uebergibt den Zeitpunkt der Antwort als `now`. Er liest selbst keine Uhr.
Nur fuer die Kennung eines neuen Datensatzes liest er sie, siehe Regel 10 in [ui-forms](ui-forms.md).
Pruefung: Linter verbietet `new Date()`, `Date.now()` und `toLocaleString` ausserhalb dieser Datei. Die Kennung bekommt
eine begruendete Ausnahme an der Zeile. Nennt die Bibliothek keine Zeit, ist der Container ausgenommen.

**10. Mach bei einem unbekannten Wert nur diesen Eintrag neutral, nie die ganze Seite kaputt.** Was der Client
ueberspringt, anzeigt oder ablehnt, steht in den Regeln 2 bis 4 in [interface](interface.md).
Beispiel: Der neue Status `paused` wird zu `{ kind: 'unknown' }`. Die Zeile zeigt „Unbekannt“, die Liste bleibt.
Pruefung: Bild im Katalog mit einem fremden Wert.

**11. Gib jeder Zeile einer Liste ihre Kennung als Schluessel, nie den Platz und nie das Objekt.** Die Uebersetzung
baut bei jedem Lesen neue Objekte. Ohne Kennung entstehen alle Zeilen neu oder tauschen ihren Zustand.
Beispiel: Die Liste laedt im Hintergrund neu. Der Fokus bleibt auf „Stornieren“ in der Zeile von Bestellung 4711.
Pruefung: Review. Eine Liste aus Datensaetzen ohne Kennung als Schluessel ist ein Befund.
