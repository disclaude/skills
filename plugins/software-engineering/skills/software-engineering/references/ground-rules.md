# Technische Grundregeln

Code ist unveraenderlich, solange nichts dagegen spricht, und der Typ sagt, was moeglich ist.

**1. Mach Variablen und Parameter unveraenderlich, veraenderlich nur mit Grund.**
Beispiel: `final var total = …`. Ein Grund ist der Zaehler einer Schleife.
Pruefung: je Sprache, siehe Tabelle unten.

**2. Veraendere keine uebergebenen Objekte.**
Beispiel: `addDiscount(order)` gibt eine neue Bestellung zurueck.
Pruefung: Review, in TypeScript der Linter mit `no-param-reassign` und der Compiler ueber `readonly`.

**3. Mach Datentypen unveraenderlich, eine Aenderung ist eine Kopie.**
Beispiel: Java `record`, TypeScript `readonly`, Swift `struct` mit `let`.
Ein Objekt, dessen Aufgabe der Zustand ist, darf sich aendern, aber nur selbst. Von aussen ist es nur lesbar.
Beispiel: `OrdersModel` in Swift mit `private(set)`.
Pruefung: Der Compiler, sobald der Typ so gebaut ist. In TypeScript verlangt der Linter `readonly` an jedem Feld.

**4. Gib Listen unveraenderlich nach aussen, veraenderlich sind sie nur lokal beim Aufbau.**
Beispiel: Java `ImmutableList<OrderItem>` oder TypeScript `readonly OrderItem[]` als Rueckgabetyp.
Pruefung: Review der Rueckgabetypen, in TypeScript der Linter.

**5. Schreib fehlende Werte in den Typ, gib nie `null` zurueck.**
Beispiel: Java `Optional<Order>`, Go `(Order, bool)`, TypeScript `Order | undefined`.
`null` ist nur an der Grenze erlaubt, in JSON und Datenbank. Der Code uebersetzt es dort sofort.
Beispiel: `"field": null` in der Fehlerantwort, siehe Regel 6 in [interface](interface.md).
Pruefung: Der Compiler in Swift und in TypeScript mit `strict`, sonst Review.

**6. Lass Ungueltiges sich nicht bauen: Pruefe beim Erzeugen und gib Fachwerten eigene Typen.**
Beispiel: `Email.parse(input)` liefert eine `Email` oder einen Fehler. Danach prueft niemand mehr.
Geld ist ein solcher Typ: eine ganze Zahl in der kleinsten Einheit und die Waehrung, nie eine Kommazahl. Im Code, im
JSON und in der Datenbank ist es dasselbe.
Beispiel: 19,99 EUR sind `{"amount": 1999, "currency": "EUR"}` und die Spalten `total_amount bigint` und
`total_currency text`.
Wie viele Nachkommastellen eine Waehrung hat, steht in ISO 4217. Teil nie fest durch 100.
Beispiel: `1999` sind in JPY 1999 Yen und in KWD 1,999 Dinar.
Feiner als die kleinste Einheit wird es nur mit einer Decision im Projekt.
Beispiel: Ein Literpreis von 1,749 EUR.
Pruefung: Im Backend ein Test je ungueltiger Eingabe durch die Schnittstelle, kein Unit-Test fuer `Email.parse`, siehe
Regeln 1 und 2 in [tests](tests.md). Ausserhalb des Backends gilt Regel 2 dort. Der
Test der Anzeige rechnet mit EUR, JPY und KWD.

**7. Bilde Zustaende als Union oder Enum ab und behandle jeden Fall.**
Beispiel: `loading`, `empty`, `error` und `filled` statt `isLoading` und `isError`.
Schreib die erlaubten Werte an eine Stelle. Schema, Filter, Adresse und Beschriftung leiten sich daraus ab, oder der
Compiler meldet jede Stelle, an der etwas fehlt.
Beispiel: „Zurueckgestellt“ kommt als `held` in `ORDER_STATUSES`. Schema, Filter und Adresse kennen es sofort, die
fehlende Beschriftung uebersetzt nicht.
Pruefung: Der Compiler, wenn kein `default` neue Faelle verschluckt. In Go Linter oder Review. Einmal einen Wert
ergaenzen: Jede Stelle folgt von selbst oder wird rot.

**8. Halte keinen globalen veraenderlichen Zustand, gib Abhaengigkeiten von aussen hinein.**
Beispiel: Uhr und Datenbank kommen ueber den Konstruktor, kein `now()` mitten im Code.
Pruefung: Linter oder Architekturtest sperrt das direkte Lesen der Uhr, ausser dort, wo sie uebergeben wird. Der Rest
ist Review.

**9. Behandle Sonderfaelle zuerst und verschachtele wenig.**
Beispiel: `if (order.isShipped()) { return …; }` steht am Anfang der Methode.
Pruefung: Review.

**10. Umgeh die Typpruefung nicht, ausser mit Begruendung im Kommentar.**
Beispiel: Kein `any`, kein `!`, kein `try!`.
Pruefung: Linter, sonst Review.

## Pruefung von Regel 1

| Sprache | Mittel | Wer prueft |
|---|---|---|
| Java | `final` an Parametern, Variablen, Feldern und Klassen | Checkstyle im Build, an Klassen ArchUnit |
| TypeScript | `const` | ESLint mit `prefer-const` und `no-param-reassign` |
| Swift | `let` | Warnung des Compilers |
| Go | Werte statt Zeiger, Parameter nicht neu zuweisen | Review |

## Ausnahmen

- Felder, die ein Framework setzt, etwa mit `@Inject`.
- Gemessene Engpaesse. Eine Vermutung reicht nicht.

## Bestand

Kommt die Pruefung in ein Repo mit Verstoessen, bekommt sie eine Restliste mit der Zahl je Datei. Die Zahl
darf nur sinken, eine neue Datei beginnt bei null. ESLint fuehrt sie selbst.
Beispiel: `eslint . --suppress-all` schreibt den Bestand in `eslint-suppressions.json`. Ein Verstoss mehr macht den Lauf
rot.
