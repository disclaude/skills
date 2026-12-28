# Benennung und Ordnung

**1. Nenn einen Begriff aus der Spec in Code, Datenbank und Oberflaeche gleich, im Code englisch uebersetzt.**
Beispiel: „Reklamation“ heisst `Complaint`, `sales.complaint` und im Ordner der Oberflaeche `complaint/`, nie
daneben `Claim`.
Die Uebersetzung steht einmal je Begriff in `glossary.md` neben den Specs, mit dem Skill `spec` also in
`.docs/specs/glossary.md`:

| Deutsch | Englisch | Bedeutung |
|---|---|---|
| Reklamation | `Complaint` | Ein Kunde meldet einen Mangel an einer gelieferten Bestellung. |

Ein neuer Begriff kommt in dem Pull Request dazu, der ihn zuerst nutzt.
Pruefung: Review. Ein Fachbegriff im Code ohne Zeile in der Tabelle ist ein Befund.

**2. Schreib Bezeichner englisch, angezeigte Texte in der Sprache der Nutzer.**
Beispiel: `cancelOrder`, auf dem Knopf steht „Stornieren“.
Pruefung: Review.

**3. Lass Namen das Ziel sagen und nimm keine Sammelnamen.**
Beispiel: `OrderTotals` statt `OrderUtils`, `OrderManager` oder `OrderHelper`.
Pruefung: Review auf `Utils`, `Manager` und `Helper` in Dateinamen und Typen. Nur in Java sucht sie ein Test.

**4. Pruef ab etwa 400 Zeilen, ob eine Datei zwei Dinge tut.** Das ist ein Hinweis, keine harte Grenze.
Beispiel: Ein Repository mit Abfragen fuer Bestellung und Rechnung wird geteilt, eine lange Tabelle von
Faellen nicht.
Pruefung: Review.

**5. Kommentier nur das Warum, in hoechstens 2 Zeilen und ohne Planungsverweise.**
Beispiel: „Der Paketdienst zaehlt Tage ab 1“ bleibt. „Laedt die Bestellung“ ueber `loadOrder` und „siehe D104“
fallen weg. Kennungen aus dem Skill `traceability` bleiben, etwa `[impl->req~order.cancel-before-shipping~1]`.
Pruefung: Review.

**6. Schreib ab drei Parametern oder Argumenten je einen pro Zeile, die schliessende Klammer allein.** Bis zwei
bleibt es eine Zeile, solange sie nicht zu lang wird. Das gilt auch in Tests. Laesst der Formatter der Sprache das nicht
zu, gewinnt er. TypeScript und Swift sind keine Ausnahme: In TypeScript formatiert der Linter und stellt den Umbruch
selbst her. In Swift verlangt ihn der Linter, und der Formatter laesst ihn stehen.
Beispiel:

```java
final var order = orders.load(id);
changeAddress.execute(
        id,
        order.version(),
        address
);
```

Pruefung: In TypeScript und Swift der Linter, sonst Review. Bestand brichst du nur um, wo der Pull Request ihn anfasst.
