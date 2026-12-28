# Oberflaeche: Formulare und Aktionen

Welcher Zustand wo liegt und wie Daten geladen werden, steht in [ui-data](ui-data.md).

```ts
type SaveState =
    | { readonly kind: 'editing' }
    | { readonly kind: 'sending' }
    | { readonly kind: 'saved'; readonly version: number }
    | { readonly kind: 'rejected'; readonly errors: readonly FieldError[] };

type Conflict = { readonly current: Address; readonly version: number };
```

`SaveState` ist der letzte Versuch. Der Konflikt steht als eigenes Feld daneben, siehe Regel 12.

Eine Formularbibliothek ist nicht vorgegeben. Ein Repo darf eine nutzen, die diese Regeln einhaelt.

## Entwurf

**1. Behandle ein Formular als Serverstand plus Aenderungen.** Ohne Aenderung zeigt es neue Serverdaten, mit Aenderung
bleibt die Eingabe stehen.
Beispiel: Ein Kollege aendert die Telefonnummer, waehrend du die Adresse schreibst. Dein Text bleibt.
Pruefung: Ein Bausteintest gibt dem Formular mitten in der Eingabe einen neuen Stand, siehe Regel 2 in
[tests-ui](tests-ui.md). Die Eingabe bleibt, wie sie war.

**2. Schick die Version mit, mit der die Eingabe begann, nicht eine inzwischen nachgeladene.** Sonst ueberschreibst du
die andere Aenderung still.
Beispiel: Du beginnst bei Version 7, der Kollege erzeugt Version 8. Das Speichern schickt 7 und ergibt 409.
Pruefung: Der Bausteintest aus Regel 1 sieht in der gemeldeten Aktion die alte Version.

**3. Behandle zurueckgenommenen Text nicht mehr als Entwurf.** Dafuer merkt sich das Formular auch den Text, bei dem die
Eingabe begann.
Beispiel: Du tippst „Hafenstrasse 2“ und stellst „Lindenweg 4“ wieder her. Inzwischen steht auf dem Server „Am Markt 1“.
Das Feld zeigt „Am Markt 1“, und beim Verlassen fragt niemand.
Pruefung: Ein Bausteintest nimmt den Text zurueck und sieht den neuen Serverstand.

**4. Behandle die eigene Aktion nicht als Konflikt.** Hebt sie die Version, geht der Entwurf mit der neuen Version ab.
Das gilt nur, wenn sie genau auf der Version aufsetzt, bei der die Eingabe begann.
Beispiel: Du tippst bei Version 7 und schaltest „Abstellen erlaubt“ ein, das ergibt Version 8. Das Speichern schickt 8
und meldet nichts. Hat vorher ein Kollege Version 8 erzeugt, schickt es weiter 7 und ergibt 409.
Pruefung: Ein Test fuehrt mitten in der Eingabe die eigene Aktion aus und speichert.

**5. Gib einem anderen Datensatz ein neues Formular, die Eingabe wandert nie mit.**
Beispiel: Du tippst bei Bestellung 4711 und oeffnest 4712. Dort steht deren Adresse, nicht dein Text.
Pruefung: Ein Test durch den Container oeffnet erst 4712, dann 4711, tippt dort und wechselt zurueck. Ohne den ersten
Besuch liegt 4712 nicht im Cache, der Ladezustand baut das Formular neu, und der Test bleibt auch mit dem Fehler gruen.

**6. Beende den Entwurf mit dem Speichern.** `saved` traegt die neue Version. Eine Eingabe, die bei einer aelteren
begann, ist damit erledigt, und das Formular zeigt wieder den Serverstand.
Beispiel: Das Backend entfernt Leerzeichen. Nach dem Speichern steht „Hafenstrasse 2“ im Feld, nicht der getippte Text.
Pruefung: Ein Bausteintest gibt dem Formular nach der Eingabe `saved` und einen bereinigten Stand.

**7. Behalt auf einer Seite vom Server den Text, den jemand vor dem Start des Skripts tippt, und schick ihn mit.**
Beispiel: Das Bestellformular steht schon da, das Skript laedt noch. „Kim“ im Feld „Name“ bleibt stehen, wenn es
startet, und kommt mit der Bestellung an.
Pruefung: Ein Browsertest haelt das Skript zurueck, tippt, laesst es laden und sendet ab.

## Senden

**8. Zeig die Meldung des Backends am Feld, ohne Feld ueber dem Absendeknopf, und behalt die Eingaben.** Zum Text siehe
Regel 6 in [interface](interface.md).
Beispiel: „Diese Mailadresse gibt es schon.“ steht unter dem Mailfeld.
Der Pfad in `field` nennt bei einer Liste auch die Zeile. Ordne die Meldung beim Eintreffen der Kennung der Zeile zu,
dann bleibt sie bei ihr, wenn der Nutzer eine andere loescht. Kennt das Formular den Pfad nicht, steht sie ueber dem
Absendeknopf.
Beispiel: `items[1].quantity` steht unter der Menge der zweiten Position.
Pruefung: Bild im Katalog mit einem Fehler am Feld und einem ohne Feld.

**9. Sperr den Knopf und die Felder waehrend des Sendens.** Was jemand jetzt noch tippt, ginge mit der Antwort
verloren.
Beispiel: Ein Doppelklick legt nur eine Bestellung an. Das Adressfeld nimmt erst nach der Antwort wieder Text an.
Der Fokus bleibt dabei stehen, siehe Regel 18 in [ui-look](ui-look.md).
Pruefung: Bild „sendet“ im Katalog, Knopf und Felder sind gesperrt.

**10. Gib einem neuen Datensatz seine Kennung im Browser, eine fuer alle Versuche.** Ein Zeitlimit sagt nicht, ob das
Anlegen ankam. Die Kennung ist eine UUIDv7 aus dem Helfer, den auch der Worker nutzt, siehe SQLite in
[database](database.md). Was das Backend damit tut, steht in Regel 10 in [transactions](transactions.md).
Beispiel: Das Formular ruft beim Oeffnen einmal `newId(now)` auf. Die Bestellung kommt an, die Antwort nicht. „Erneut
versuchen“ schickt dieselbe Kennung, und es bleibt bei einer Bestellung. Die naechste bekommt eine neue.
Pruefung: Ein Test durch den Container verliert die erste Antwort und sendet noch einmal. Der Server im Test haelt wie
das Backend fest, was angelegt ist, und hat danach eine Bestellung.

## Konflikt

**11. Ueberschreib bei einem Konflikt nie still.** Der Nutzer sieht den neuen Stand neben seiner Eingabe und
entscheidet. Den Konflikt erkennst du am Code `version_conflict`, siehe Regel 7 in [interface](interface.md). Jedes
andere 409 ist ein Fehler nach Regel 8.

| Der Nutzer waehlt | Folge |
|---|---|
| „Neuen Stand uebernehmen“ | Die Eingabe faellt weg, das Formular zeigt den neuen Stand. |
| „Meine Eingabe behalten“ | Die Eingabe bleibt und geht beim Speichern mit der neuen Version ab. |

Beispiel: „Inzwischen geaendert“ zeigt die neue Lieferadresse neben der getippten.
Pruefung: Bild „Konflikt“ im Katalog mit beiden Knoepfen.

**12. Lass Meldung und fremden Stand stehen, bis der Nutzer entschieden hat.** Das gilt auch, wenn der naechste Versuch
aus einem anderen Grund scheitert.
Beispiel: Nach „Inzwischen geaendert“ drueckt der Nutzer noch einmal „Speichern“, der Server antwortet mit 503. Danach
stehen beide Meldungen da, und die fremde Adresse ist weiter zu lesen.
Pruefung: Ein Test durch den Container laesst auf den Konflikt ein 503 folgen.

**13. Lies nach `version_conflict` den Datensatz neu.** Die Fehlerantwort enthaelt den neuen Stand nicht. Scheitert auch
dieses Lesen, bleibt die Eingabe mit ihrer alten Version stehen. Daneben steht der Fehler mit „Erneut versuchen“, das
nur noch einmal liest. Ueberschrieben wird nichts.
Beispiel: `PUT …/address` ergibt 409 mit dem Code, `GET …/address` liefert Version 8. Ohne Antwort steht dort: „Die
Adresse wurde inzwischen geaendert. Der neue Stand laesst sich gerade nicht laden.“
Pruefung: Ein Test durch den Container beantwortet das Lesen nach dem Konflikt mit 503. Die Eingabe steht noch da, und
„Erneut versuchen“ zeigt den neuen Stand.

**14. Behandle den eigenen Text auf dem Server als gespeichert, nicht als Konflikt.** Die Antwort auf einen frueheren
Versuch ging dann verloren. Vergleich nur die Felder des Formulars und so, wie das Backend sie bereinigt.
Beispiel: Das Speichern von „Hafenstrasse 2“ mit Leerzeichen am Ende bleibt ohne Antwort, kommt aber an. Der zweite
Versuch ergibt 409, auf dem Server steht „Hafenstrasse 2“. Die Seite zeigt „Hafenstrasse 2“ und keine Meldung.
Pruefung: Ein Test durch den Container antwortet beim zweiten Versuch mit 409, und das Lesen danach liefert den eigenen
Text.

## Aktionen

**15. Zeig den Erfolg erst nach der Antwort.** Ausnahme sind umkehrbare Kleinigkeiten.
Beispiel: „Gesehen“ wirkt sofort, „Bestellung stornieren“ erst nach der Antwort.
Pruefung: Review jeder vorweggenommenen Aenderung.

**16. Frag nur nach, was sich nicht zuruecknehmen laesst, und nenn auf dem Knopf die Handlung.**
Beispiel: „Bestellung 4711 stornieren?“ mit „Stornieren“, nicht „OK“.
Pruefung: Review.

**17. Zeig Fehler am Ort der Aktion, bis sie behoben sind.** Eine Kurzmeldung zeigt hoechstens Erfolg.
Beispiel: Scheitert das Stornieren, steht der Grund neben dem Knopf und verschwindet nicht nach fuenf Sekunden.
Pruefung: Review. Eine Kurzmeldung mit Fehlertext ist ein Befund.

## Verlassen

**18. Warn beim Verlassen mit ungespeicherten Aenderungen.** Navigieren kann nur der Container. Er sperrt das Verlassen,
solange es eine Aenderung gibt, und hebt die Sperre nach dem Speichern auf.
Beispiel: Wer mit getipptem Text zurueckgeht, liest „Aenderungen an der Lieferadresse verwerfen?“ mit „Weiter
bearbeiten“ und „Verwerfen“.
Ausnahme: Ein Formular auf einer oeffentlichen Website, das nur etwas Neues abschickt, warnt nicht. Wer den Tab
schliesst, verliert seinen Text.
Beispiel: Das Kontaktformular laesst den Besucher ohne Frage gehen.
Pruefung: Ein Test durch den Container bleibt, verwirft und verlaesst nach dem Speichern ohne Frage. Zurueck im Browser
und das Schliessen des Fensters probiert das Review aus.

**19. Meld aus dem Formular ueber `onAction`, wenn eine Aenderung entsteht und wenn sie wieder weg ist.** Weg ist sie,
wenn der Nutzer sie verwirft oder den Text zuruecknimmt. Der Entwurf liegt im Formular, der Container weiss sonst nichts
davon.
Beispiel: Beim Tippen meldet das Formular `{ type: 'edit' }`, bei „Neuen Stand uebernehmen“ `{ type: 'discard' }`.
Pruefung: Ein Bausteintest sieht beide Meldungen.

**20. Leg in einer nativen App das Formular in ein Blatt, das sich mit einem Entwurf nicht wegziehen laesst, wenn sich
die Geste „Zurueck“ nicht abfragen laesst.** Regel 19 entfaellt dort: Das Modell weiss selbst, ob es einen Entwurf gibt.
Beispiel: Das Blatt „Lieferadresse“ geht mit getipptem Text nur ueber „Abbrechen“ zu, und das fragt nach.
Pruefung: Review. Das Blatt mit Entwurf nach unten ziehen, es bleibt offen.
