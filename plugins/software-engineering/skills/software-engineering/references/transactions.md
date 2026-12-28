# Transaktionen und Parallelitaet

Gilt fuer PostgreSQL. SQLite steht unten, auch Cloudflare D1 ohne offene Transaktion.

```java
// ChangeAddressUsecase
public ChangeAddressResult execute(
        final OrderId id,
        final Version seen,
        final Address address,
        final Actor actor
) {
    return transactions.run(actor, () -> {
        final var order = orders.lock(id);
        if (!order.version().equals(seen)) {
            return new ChangeAddressResult.ChangedMeanwhile();
        }
        orders.save(order.withAddress(address));
        outbox.add(new AddressChangedMail(id));
        return new ChangeAddressResult.Changed();
    });
}
```

**1. Mach jeden Vorgang zu genau einer Transaktion und oeffne sie im Vorgang.** Er kennt kein SQL und bekommt
nur eine Funktion, die alles darin zusammen ausfuehrt.
Beispiel: `transactions.run(actor, …)`. Der Ausloeser `actor` geht an den Trigger aus Regel 3 in
[database](database.md). Ein Repository oeffnet nie selbst eine Transaktion.
Ausnahme: Braucht ein Vorgang mittendrin die Antwort eines fremden Dienstes, sind es zwei Transaktionen mit dem Aufruf
dazwischen. Die erste speichert den Stand als offen, die zweite das Ergebnis, wenn er dann noch offen ist.
Beispiel: Die Zahlung steht als `pending` in der Datenbank. Ihre Kennung ist der Schluessel fuer den Zahlungsdienst,
siehe Regel 5 in [external-services](external-services.md). Nach der Antwort steht sie auf `paid` oder `declined`.
Bricht es dazwischen ab, fragt ein Job bei alten offenen Zahlungen mit dem Schluessel nach. Kennt der Dienst ihn nicht,
schickt der Job die Zahlung mit demselben Schluessel noch einmal. „Zahlung laeuft“ ist ein eigener Zustand der
Oberflaeche, siehe Regel 7 in [use-cases](use-cases.md).
Ein solcher Vorgang laeuft nie in einem anderen (Regel 8), sonst stuende der Aufruf doch in einer offenen Transaktion.
Ist die Antwort unwichtig, etwa bei einer Mail, bleibt es bei einer Transaktion und der Ausgangstabelle aus Regel 4.
Pruefung: Architekturtest: Nur Vorgaenge rufen `run` auf. Ein Test bricht mittendrin ab und findet nichts
gespeichert. Bei zwei Transaktionen bricht einer nach dem Aufruf ab: Der Job traegt das Ergebnis nach, und es gibt eine
Zahlung.

**2. Verlang die gelesene Version und lehn eine veraltete ab, wenn der Vorgang etwas ueberschreibt, das der Nutzer
gesehen haben muss.** Das betrifft nur Zeilen, die mehr als eine Person aendern darf, siehe Regel 3 in
[database](database.md).
Beispiel: Zwei Mitarbeiter oeffnen dieselbe Bestellung. Wer als Zweiter speichert, bekommt
`ChangedMeanwhile`, und der Eingang macht daraus 409 mit dem Code `version_conflict`, siehe Regel 7 in
[interface](interface.md).
Gegenbeispiel: Stornieren ohne Eingabe ueberschreibt nichts. Sperre und Fachregel genuegen.
Pruefung: Ein Test speichert zweimal mit derselben Version.

**3. Sperr in fester Reihenfolge, das Ganze zuerst.**
Beispiel: Erst die Bestellung, dann ihre Positionen. Wer nur eine Position aendert, sperrt trotzdem zuerst die
Bestellung.
Mehrere gleichartige Zeilen sperrst du nach Kennung sortiert, ueber Fachgebiete zuerst die des aufrufenden.
Beispiel: Zwei Bestellungen wollen Tasse und Teller, eine in umgekehrter Reihenfolge. Beide sperren zuerst die Tasse.
Ohne Sortierung wartet jede auf die andere, und PostgreSQL bricht eine ab.
Pruefung: Review. Die Reihenfolge steht einmal je Fachgebiet am Repository. Ein Test haelt den Teller gesperrt, startet
die Bestellung, die mit ihm beginnt, dann die andere. Ohne Sortierung ist er rot.

**4. Ruf in einer offenen Transaktion nichts ueber das Netz auf.** Lade Dateien vorher hoch und schreib Mails in
eine Ausgangstabelle.
Beispiel: `outbox.add` speichert eine Zeile, ein Job verschickt sie nach dem Commit.
Einen Upload macht der Vorgang vor `run`.
Pruefung: Review. Innerhalb von `run` steht kein Aufruf eines fremden Dienstes.

**5. Sichere „hoechstens eins“ mit einem eindeutigen Index, nicht durch vorheriges Nachsehen.**
Beispiel: `CREATE UNIQUE INDEX … ON sales.cart (customer_id) WHERE state = 'open'`.
Bei Zeitraeumen nimm `EXCLUDE` und sperr vorher das Ganze, sonst koennen gleichzeitige Vorgaenge im Deadlock
enden.
Beispiel: Lieferfenster eines Fahrzeugs ueberschneiden sich nie. Der Vorgang sperrt das Fahrzeug, dann greift
`EXCLUDE USING gist (vehicle_id WITH =, tstzrange(starts_at, ends_at) WITH &&)`, mit der Erweiterung `btree_gist`.
„Hoechstens N“ kann kein Index. Sperr das Ganze und zaehl danach in einer eigenen Abfrage. Zaehlt dieselbe Abfrage, die
sperrt, sieht sie nach dem Warten noch den alten Stand.
Beispiel: Ein Kunde hat hoechstens fuenf offene Bestellungen. Der Vorgang sperrt den Kunden, zaehlt und fuegt ein.
Pruefung: Ein Test fuer Gleichzeitigkeit, siehe Regel 5 in [tests](tests.md). Bei „hoechstens N“ kommen zwei
Bestellungen gleichzeitig zu vier offenen dazu, ohne Sperre sind es danach sechs.

**6. Raeum verwaiste Dateien mit einem Job auf.** Sie entstehen, wenn das Speichern nach dem Hochladen
scheitert.
Beispiel: Der Job loescht Dateien ohne Zeile, die aelter als ein Tag sind.
Pruefung: Ein Test mit einer alten verwaisten, einer neuen und einer benutzten Datei. Nur die erste geht.

**7. Gib jeder Abfrage eine Frist, auch dem Warten auf eine Sperre.** PostgreSQL wartet sonst unbegrenzt. Setz sie an
einer Stelle fuer alle Verbindungen der Anwendung, damit auch Jobs sie haben. Eine Migration darf laenger brauchen.
Beispiel: `statement_timeout` zaehlt das Warten mit. Haelt ein anderer Vorgang die Bestellung gesperrt, bricht das
Stornieren danach ab, und der Eingang antwortet mit 503, siehe Regel 9 in [interface](interface.md).
Das Backend gibt klar vor dem Client auf, sonst liest niemand den Text zu 503. Der Browser wartet acht Sekunden, siehe
Regel 14 in [ui-data](ui-data.md). Das Warten im Backend dauert deshalb zusammen hoechstens sechs, zwei bleiben fuer den
Weg durch das Netz.
Beispiel: Drei Sekunden fuer eine freie Verbindung und drei fuer die Sperre, oder sechs fuer die ganze Anfrage.
Nimmt die Anfrage eine Datei an, zaehlen die sechs erst, wenn die Datei angekommen ist.
Pruefung: Ein Test haelt die Sperre laenger als die Frist und bekommt 503. Das Review rechnet die Fristen zusammen.

**8. Lass einen Vorgang, den ein anderer aufruft, sich dessen offener Transaktion anschliessen.**
Beispiel: Stornieren gibt ueber den Vorgang aus `stock` auch den Lagerbestand frei, oder nichts davon wird gespeichert.
Pruefung: Ein Test laesst den aeusseren Vorgang nach dem inneren abbrechen und findet von beiden nichts gespeichert.

**9. Entscheide vor dem ersten Schreiben.** Eine zurueckgegebene Ablehnung bricht die Transaktion nicht ab und speichert
sonst die halbe Aenderung.
Gegenbeispiel: Der Vorgang bucht die Ware zurueck und gibt erst danach `AlreadyShipped` zurueck. Die Bestellung bleibt
versandt, die Ware steht trotzdem wieder im Lager.
Pruefung: Der Test je Ablehnung findet den Stand unveraendert.

**10. Leg einen Datensatz mit einer Kennung aus dem Browser nur einmal an.** Warum sie von dort kommt, steht in Regel 10
in [ui-forms](ui-forms.md). Sieh zuerst nach, ob es sie schon gibt. Sonst entscheide und fueg die Zeile als erstes
Schreiben mit `ON CONFLICT (id) DO NOTHING` ein. Gibt es sie schon oder kommt dabei keine Zeile dazu, weil ein
gleichzeitiger Versuch schneller war, schreib nichts und vergleich den vorhandenen Datensatz:

| Vorhandener Datensatz | Ausgang |
|---|---|
| gleicher Besitzer, gleicher Inhalt | derselbe wie beim ersten Mal, es ist derselbe Versuch |
| fremder Besitzer oder anderer Inhalt | Ablehnung, siehe Regel 9 in [security](security.md) |

Vergleich nur, was der Nutzer geschickt hat, und so, wie das Backend es bereinigt. Der Status zaehlt nicht mit.
Beispiel: Die Bestellung ist inzwischen storniert. Der zweite Versuch ist trotzdem derselbe.
Beispiel: Kommt die Bestellung zweimal mit derselben Kennung an, gibt es eine Bestellung und eine Mail.
Musst du ablehnen, nachdem du auf eine Sperre gewartet hast, sieh vorher noch einmal nach der Kennung.
Beispiel: Zwei gleiche Versuche wollen das letzte Stueck. Der zweite wartet auf die Sperre und sieht dann Bestand null.
Die Bestellung gibt es aber schon, also ist er derselbe Versuch und nicht „ausverkauft“.
Hat die Tabelle einen zweiten eindeutigen Index, faengt `ON CONFLICT (id)` ihn nicht ab. Scheitert das Einfuegen daran,
sieh nach dem Abbruch in einer neuen Transaktion nach der Kennung.
Beispiel: Die Bestellnummer ist auch eindeutig. Der zweite Versuch scheitert an ihr und findet danach die Bestellung.
Pruefung: Ein Test schickt dieselbe Bestellung zweimal und findet eine Bestellung und eine Mail, ein zweiter schickt
beide gleichzeitig.

## SQLite im eigenen Prozess

Hier gibt es offene Transaktionen, aber nur eine schreibt zur selben Zeit. Beginn eine schreibende deshalb mit
`BEGIN IMMEDIATE`. Ein gleichzeitiger Vorgang wartet dann schon am Anfang und sieht danach den neuen Stand.
Beispiel: Zwei gleiche Versuche legen eine Bestellung an. Der zweite wartet, findet sie und braucht kein `ON CONFLICT`.
Pruefung: Der Test mit zwei gleichzeitigen Versuchen wird ohne `IMMEDIATE` rot.

## Cloudflare D1

- D1 kennt keine offene Transaktion, in der du zwischendurch entscheidest, und keine Sperre einzelner Zeilen. Die
  Bedingung im Schreibbefehl sichert die Aenderung ab.
  Beispiel: `UPDATE … SET status = 'cancelled' WHERE id = ? AND status = ?` mit dem gelesenen Status. Aendert es keine
  Zeile, war eine andere Anfrage schneller. Verlangt Regel 2 die Version, heisst die Bedingung `row_version = ?`.
- Die Ausnahme aus Regel 1 sind hier zwei `batch` mit dem Aufruf dazwischen.
- „Hoechstens N“ aus Regel 5 zaehlt der Schreibbefehl selbst. Aendert er keine Zeile, ist die Grenze erreicht.
  Beispiel: `INSERT INTO customer_order … SELECT … WHERE (SELECT count(*) FROM customer_order WHERE …) < 5`
  Im `batch` steht er zuletzt, denn er aendert die Zahl. Die Mail davor traegt dieselbe Bedingung, und ihr
  Fremdschluessel ist `DEFERRABLE INITIALLY DEFERRED`, weil es die Bestellung da noch nicht gibt.
- Mehrere Schreibbefehle gehoeren gemeinsam in einen `batch`. Null Zeilen brechen ihn nicht ab, deshalb tragen alle
  Befehle darin dieselbe Bedingung.
- Der Befehl, der die Version hebt, steht zuletzt. Steht er vorn, treffen die Befehle dahinter nichts mehr, und die
  halbe Aenderung ist gespeichert, ohne Fehler. Dasselbe gilt fuer jede Spalte aus der Bedingung, etwa den Status.
  Beispiel, beide Befehle in einem `batch`:

```sql
INSERT INTO outbox (order_id, kind)
SELECT id, 'address-changed' FROM customer_order WHERE id = ?1 AND row_version = ?2;

UPDATE customer_order SET street = ?3, row_version = row_version + 1 WHERE id = ?1 AND row_version = ?2;
```

Ob gespeichert ist, sagt die Zahl der geaenderten Zeilen des letzten Befehls.
Pruefung: Ein Test speichert und findet Adresse und Mail, einer speichert mit veralteter Version und findet keines von
beiden.

Beim Anlegen nach Regel 10 laesst du `ON CONFLICT` in einem `batch` weg. Die doppelte Kennung bricht dann den ganzen
`batch` ab, und du vergleichst danach den vorhandenen Datensatz.
