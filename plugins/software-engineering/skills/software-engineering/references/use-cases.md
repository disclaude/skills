# Use Cases

Ein Use Case ist ein Ziel einer Person oder eines Systems, kein Endpunkt und keine Klasse. Der **Vorgang**
ist der Code, der ihn im Backend ausfuehrt.

**1. Beschreibe neues Verhalten zuerst als Use Case.** Mit Skill `spec` stehen Wer, Ziel und Regeln in der
Anforderung, und jedes Szenario ist ein Ausgang. Ohne ihn stehen die vier Felder im Ticket oder Pull Request.

| Feld | Beispiel |
|---|---|
| Wer | Kunde |
| Ziel | Eine Bestellung stornieren |
| Regeln | Nur die eigene Bestellung, nur vor dem Versand |
| Ausgaenge | storniert · gibt es nicht · nicht erlaubt · schon versandt · schon storniert |

Ausgaenge sind nur fachliche. Technische wie 401, 500 und 503 stehen nicht in der Liste. Der Ausfall eines
fremden Dienstes ist dagegen ein Ausgang, siehe Regel 6 in [external-services](external-services.md). „Inzwischen
geaendert“ steht darin, wenn der Vorgang nach Regel 2 in [transactions](transactions.md) eine Version verlangt.
Beispiel: Das Aendern der Adresse hat diesen Ausgang, das Stornieren nicht.
Zeigt oder erfragt der Use Case einen Wert, den [ui-fields](ui-fields.md) nicht kennt, steht dabei, wie er aussieht und
wonach man ihn sucht.
Beispiel: Filiale, „Koeln Mitte (K02)“, gesucht nach Ort und Kuerzel.
Pruefung: Review. Alle vier Felder sind beantwortet.

**2. Schneide Code nach Fachgebiet, darin nach Vorgang.** Ein Fachgebiet ist ein Teil des Geschaefts mit eigenen
Begriffen und Tabellen, etwa Bestellung oder Lager.
Beispiel: `order/` enthaelt Vorgang, Fachregeln und Repository der Bestellung. Einen gemeinsamen Ordner
`repositories/` gibt es nicht.
Pruefung: Review.

**3. Gib jedem aendernden Vorgang genau einen benannten Einstieg.**
Beispiel: `cancelOrder` und `changeAddress`, nie ein `updateOrder` fuer alles.
Pruefung: Review. Der Name nennt das Ziel, nicht die Tabelle.

**4. Waehle die Form des Vorgangs nach der Sprache.**

| Sprache | Form | Beispiel |
|---|---|---|
| Java | eine Klasse je Vorgang | `CancelOrderUsecase` |
| Go | eine Methode am Fachtyp, kleingeschrieben | `func (o *Orders) cancel(…)` |
| TypeScript | eine Funktion je Vorgang, Abhaengigkeiten sind Parameter | `cancelOrder(db, order, actor)` |
| Swift, native App | eine Methode am Modell des Bereichs, die Fachregel bleibt im Backend | `OrdersModel.cancel(id)` |

In Go fuehrt so von aussen nur der Zugang zum Vorgang.
Pruefung: Review, in Go zusaetzlich der Compiler.

**5. Baue fuer einfaches Lesen ohne Fachregel keinen eigenen Vorgang.** Die Berechtigung bleibt Pflicht, siehe
Regel 5 in [backend-layers](backend-layers.md).
Beispiel: Die Liste der eigenen Bestellungen braucht kein `ListOrdersUsecase`.
Pruefung: Review. Eine Klasse, die nur durchreicht, faellt weg.

**6. Benenne Aktionen der Oberflaeche nach der Absicht.**
Beispiel: `{ type: 'cancelOrder' }` oder am Teil `onCancel`, nicht `submit` oder `onClick`.
Pruefung: Review.

**7. Mach im Backend jeden Ausgang zu einem benannten Fall. Gib der Oberflaeche einen eigenen Zustand nur, wo sie sich
anders verhaelt.** Ablehnungen, die nur einen Text zeigen, teilen sich `rejected` und zeigen den Text des Backends
unveraendert. Mehr als Status und Text bekommt der Client dafuer nicht, siehe Regeln 6 und 7 in
[interface](interface.md).
Beispiel: „Schon versandt“ und „nicht erlaubt“ teilen sich `rejected`. Der Versionskonflikt hat zwei Knoepfe und damit
einen eigenen Zustand.
Pruefung: Der Compiler, wenn Ausgaenge und Zustaende je eine Union sind und jeder Fall behandelt wird.

**8. Schreibe je Ausgang einen Backend-Test und je Zustand der Oberflaeche eine Story.** Ein Vorgang ohne Oberflaeche
braucht nur die Tests.
Beispiel: „Schon versandt“ und „nicht erlaubt“ ergeben zwei Tests und eine Story. Der naechtliche Job, der verwaiste
Dateien loescht, hat keine Story.
Pruefung: Review. Die Ausgaenge gegen die Namen der Tests halten, die Zustaende gegen die Stories.

**9. Bau nur, was beschrieben oder abgesprochen ist.** Faellt unterwegs etwas Fehlendes auf, wird es ein eigener Use
Case.
Beispiel: Beim Warenkorb faellt auf, dass Gutscheine fehlen. Sie kommen als eigener Use Case, nicht nebenbei.
Pruefung: Review. Neues Verhalten ohne Beschreibung ist ein Befund.
