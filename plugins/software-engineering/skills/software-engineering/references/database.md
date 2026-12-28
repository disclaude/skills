# Datenbank

Gilt fuer PostgreSQL, bei neuen Projekten und neuen Tabellen. SQLite steht unten.

```sql
CREATE TABLE sales.order_item (
    id          uuid        PRIMARY KEY DEFAULT uuidv7(),
    order_id    uuid        NOT NULL,
    product_id  uuid        NOT NULL,
    quantity    integer     NOT NULL,
    created_at  timestamptz NOT NULL,
    created_by  text        NOT NULL,
    updated_at  timestamptz NOT NULL,
    updated_by  text        NOT NULL,
    row_version bigint      NOT NULL,
    CONSTRAINT order_item_order_fk FOREIGN KEY (order_id) REFERENCES sales.customer_order (id) ON DELETE CASCADE,
    CONSTRAINT order_item_product_fk FOREIGN KEY (product_id) REFERENCES catalog.product (id) ON DELETE RESTRICT,
    CONSTRAINT order_item_quantity_positive CHECK (quantity > 0)
);
CREATE INDEX order_item_order_idx ON sales.order_item (order_id);
```

**1. Gib jedem Fachgebiet genau ein eigenes Schema, auch fuer eine einzige Tabelle, und nenn Tabellen immer mit
Schema.** So erkennt der Architekturtest schon am Schema, wer fremde Tabellen liest, siehe Regel 8 in
[backend-layers](backend-layers.md). Schema und Tabelle heissen verschieden.

| Fachgebiet | Schema | Darin |
|---|---|---|
| Bestellung, `order` | `sales` | `sales.customer_order`, `sales.order_item` |
| Reklamation, `complaint` | `service` | `service.complaint` |
| Produkt, `product` | `catalog` | `catalog.product` |
| Lager, `stock` | `stock` | nur Bestand und Reservierungen |

Beispiel: `sales.order_item`, auch in Abfragen und Migrationen.
Preis: Auch ein kleines Fachgebiet braucht eine Zeile mehr in Migration und Architekturtest.
Pruefung: Ein Test liest den Katalog und findet keine Fachtabelle in `public`. Dass kein Schema zwei Fachgebieten
gehoert, prueft das Review.

**2. Nimm UUIDv7 als Schluessel und lass die Datenbank ihn erzeugen.**
Beispiel: `DEFAULT uuidv7()`. Die Anwendung liest ihn mit `RETURNING` zurueck.
Ausnahme: Legt der Nutzer im Browser einen Datensatz an, kommt der Schluessel von dort, auch er eine UUIDv7, siehe
Regel 10 in [ui-forms](ui-forms.md).
Beispiel: Eine neue Bestellung bringt ihre Kennung mit, ihre Positionen bekommen sie von der Datenbank.
Pruefung: Katalogtest auf Typ und Vorgabewert.

**3. Gib einer Fachtabelle denselben Kopf aus wer, wann und Version, gepflegt von Triggern, sobald mehr als eine
Person die Zeile aendern darf.**
Beispiel: Bestellpositionen aendern Kunde und Mitarbeiter, sie haben die fuenf Spalten ab `created_at`. Die
Anwendung setzt sie nie selbst. Die Merkliste aendert nur ihr Kunde, sie hat keine davon.
Die Funktion fuer den Trigger steht in [`header.sql`](../templates/header.sql). Sie liest den Ausloeser aus der
Transaktion und lehnt Schreiben ohne ihn ab. `transactions.run(actor, …)` setzt ihn dort.
Pruefung: Katalogtest auf Spalten und Trigger. Tabellen ohne Kopf stehen als Liste im Test.

**4. Gib jeder Beziehung einen Fremdschluessel mit ausdruecklichem `ON DELETE`.**
Beispiel: Positionen gehen mit der Bestellung (`CASCADE`), ein Produkt mit Positionen bleibt (`RESTRICT`).
Pruefung: Katalogtest: Jede Spalte `*_id` hat einen Fremdschluessel. Ausnahmen stehen mit Grund als Liste im Test.
`ON DELETE` prueft das Review.
Beispiel: `payment_provider_id` ist die Kennung beim Zahlungsdienst, `row_id` im Protokoll aus Regel 6 nennt eine
geloeschte Zeile.

**5. Verbiete in der Datenbank, was die Fachregel verbietet, mit benanntem Constraint.**
Beispiel: `order_item_quantity_positive`. Das Repository uebersetzt den Namen in einen Ausgang.
Pruefung: Ein Test je Constraint, der dagegen verstoesst.

**6. Loesch wirklich und protokollier das Loeschen, ohne `deleted_at`.** Das Protokoll schreibt ein
Trigger an jeder Tabelle mit Kopf (Regel 3), auch fuer Zeilen, die per `CASCADE` mitgehen. Er steht in
[`deletion.sql`](../templates/deletion.sql) und lehnt Loeschen ohne Ausloeser ab.
Die Eintraege bleiben ein Jahr, je Projekt aenderbar. Danach loescht sie ein Job, siehe Regel 5 in
[security](security.md). Er protokolliert sich nicht selbst, denn das Protokoll hat keinen Kopf und keinen Trigger.
Beispiel: Ein Eintrag nennt Tabelle, Schluessel, Ausloeser und Zeit, nicht den geloeschten Inhalt.
Pruefung: Katalogtest: Keine Spalte `deleted_at`, und jede Tabelle mit Kopf hat den Trigger. Ein Test loescht eine
Bestellung mit zwei Positionen und findet drei Eintraege. Einer stellt die Uhr ein Jahr vor, laesst den Job laufen und
findet keinen mehr.

**7. Fuehr Historie nur, wo jemand sie braucht, und dann unveraenderlich.**
Beispiel: `catalog.price_history` lehnt `UPDATE` und `DELETE` per Trigger ab. Die Merkliste hat keine.
Ausnahme: Ist eine Loeschfrist abgelaufen, loescht der Loeschjob auch die Historie, ueber einen eigenen,
protokollierten Weg, etwa eine Datenbankrolle, die nur er nutzt. Die Anwendung kann es nie.
Pruefung: Ein Test vergleicht die Spalten der Verlaufstabelle mit denen der Tabelle. Ein zweiter loescht als
Anwendung und wird abgelehnt.

**8. Schreib Migrationen nur vorwaerts, stell den Bestand darin mit um und lass die vorige Version der Anwendung
weiterlaufen.** Ab dem Merge auf den Default-Branch bleibt die Datei unveraendert.
Beispiel: Eine neue Pflichtspalte wird in derselben Migration gefuellt. Sie hat einen Vorgabewert, denn die vorige
Version kennt sie beim Einfuegen nicht. Ein Fehler bekommt eine neue Migration.
Aendert die Migration Zeilen einer Tabelle mit Kopf, setzt sie vorher den Ausloeser. Sonst lehnt der Trigger sie ab.
Den Test dazu beschreibt Regel 18 in [tests](tests.md).
Umbenennen dauert vier Versionen. So fehlt nach einem Schritt zurueck nichts:

| Version | Migration | Anwendung |
|---|---|---|
| 1 | legt die neue Spalte ohne Pflicht an und fuellt sie aus der alten | schreibt beide, liest die alte |
| 2 | gleicht die neue noch einmal ab und macht sie zur Pflicht | schreibt beide, liest die neue |
| 3 | nimmt der alten die Pflicht | nutzt nur die neue |
| 4 | entfernt die alte | nutzt nur die neue |

Beispiel: `address` wird zu `delivery_address`. Schriebe schon Version 2 nur die neue Spalte, laese Version 1 nach dem
Rueckweg eine alte Adresse. Der zweite Abgleich holt nach, was die Version davor waehrend des Wechsels schrieb.
Faellt eine Spalte ganz weg, genuegen die Schritte 3 und 4.
Pruefung: Die CI bricht, wenn der Diff eine Migration des Default-Branches aendert. Entfernt eine Migration etwas, nennt
der Pull Request die Version, die es schon nicht mehr nutzt.

**9. Gib jeder Liste eine Obergrenze samt Weg zum Rest und jedem Index eine Abfrage.**
Beispiel: Hoechstens 100 Bestellungen je Seite, `next` in der Antwort fuehrt zur naechsten. Der
Index auf `customer_id` gehoert zu „meine Bestellungen“.
Bei einem Fremdschluessel zaehlt auch das Loeschen der Gegenseite als Abfrage. PostgreSQL legt diesen Index nicht selbst
an. Ein mehrspaltiger mit der Spalte vorn genuegt.
Beispiel: Bestellungen werden geloescht, also hat `order_id` in `sales.order_item` einen Index.
Pruefung: Ein Test legt mehr als die Obergrenze an und erreicht auch den letzten Eintrag. Die Abfrage
zum Index nennt der Pull Request.

**10. Leg den Kopf aus Regel 3 im Code zusammen mit dem Schluessel in einen gemeinsamen Typ `Versioned`.** Das
Repository befuellt ihn. Einen zweiten Typ nur fuer wer und wann gibt es nicht.
Beispiel: Bestellung und Position tragen beide `Versioned`, keine zaehlt die sechs Felder selbst auf.
Pruefung: Review. Ein eigener Typ fuer einen Teil des Kopfs ist ein Befund.

**11. Nutz fuer den Kopf in Backend und Frontend dieselben Namen und leg die Felder im JSON flach neben die uebrigen.**

| Spalte | Feld in Code und JSON |
|---|---|
| `id` | `id` |
| `row_version` | `version` |
| `created_at`, `updated_at` | `createdAt`, `updatedAt` |
| `created_by`, `updated_by` | `createdBy`, `updatedBy` |

Beispiel: `{"id": "…", "version": 3, "createdAt": "…", …, "quantity": 2}`, kein Unterobjekt `versioned`.
Pruefung: Ein Test findet die sechs Felder auf der obersten Ebene der Antwort.

## SQLite, etwa Cloudflare D1

Die Regeln 4 bis 11 gelten. Anders ist:

- Es gibt keine Schemas, fremde Tabellen findet hier nur das Review. Es gibt auch keine eingebaute UUIDv7. Der Schluessel kommt aus der Anwendung, im Worker aus einem kleinen
  Helfer mit eigenem Test. Die Zeit bekommt er als Parameter.
  Beispiel: `const id = newId(now)` in `repository.ts`.
- Den Kopf aus Regel 3 setzt das Repository, denn ein schreibender Trigger kostet zusaetzliche Zeilen.
- Auch das Protokoll aus Regel 6 schreibt das Repository, denn ein Trigger erfaehrt in SQLite nicht, wer loescht. Je
  Tabelle mit Kopf, auch fuer jede, die per `CASCADE` mitgeht, steht ein `INSERT … SELECT` vor dem `DELETE`: in D1 im
  selben `batch` und mit derselben Bedingung, sonst in derselben Transaktion.
  Beispiel: `INSERT INTO deletion … SELECT 'order_item', id, ?2, ?3 FROM order_item WHERE order_id = ?1`.
  Eine vergessene Tabelle findet hier kein Katalogtest, nur der Test, der eine Bestellung mit Positionen loescht.
- D1 rechnet nach gelesenen und geschriebenen Zeilen ab. Sichere im Test `rows_read` und `rows_written` zu.
- Zahlen, die viel oefter gezeigt als geaendert werden, stehen als Zaehler-Spalte in der Zeile.
