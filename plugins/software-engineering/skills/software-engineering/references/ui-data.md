# Oberflaeche: Zustand, Laden, Antworten

Formulare und Aktionen stehen in [ui-forms](ui-forms.md).

## Welcher Zustand liegt wo

| Zustand | Ort | Beispiel |
|---|---|---|
| Daten vom Server | Query-Cache, der Zwischenspeicher der Bibliothek fuer Abfragen | Liste der Bestellungen |
| Was Neuladen, Teilen und Zurueckgehen ueberlebt | Adresse | Filter, Seite |
| Entwurf eines Formulars | Formular, bis gespeichert ist | neue Lieferadresse |
| Alles Uebrige | Komponente, die es braucht | „Menue offen“ |

**1. Halte Daten vom Server nur im Query-Cache und kopier sie nie in eigenen Zustand.** Getippter Text sowie Text und
Version, bei denen die Eingabe begann, sind keine Kopie, der ganze Datensatz schon.
Beispiel: Die Liste kommt aus der Abfrage, nicht zusaetzlich aus einer Variablen der Seite. Das Formular merkt sich
„Hafenstrasse 2“ und Version 7, nicht die Bestellung.
Verlangt die Bibliothek eine Kopie, steht sie einmal in `queries.ts`, nie in Container oder View.
Beispiel: Wer von Seite 1 auf 2 und zurueck blaettert, sieht durch einen Fehler der Bibliothek weiter Seite 2. Eine
Kopie jeder Antwort in `queries.ts` behebt das.
Pruefung: Review. Ein Datensatz vom Server in eigenem Zustand ist ein Befund.

**2. Leg in die Adresse, was beim Neuladen, Teilen oder Zurueckgehen erhalten bleiben soll.**
Beispiel: `/orders?status=open&page=2`
Pruefung: Review. Die Seite neu laden und denselben Stand sehen.

**3. Lies die Adresse in einer Funktion je Bereich.** Ungueltiges faellt weg, Standardwerte stehen nicht darin.
Beispiel: `?page=abc` zeigt Seite 1 statt eines Fehlers. Seite 1 selbst steht nicht in der Adresse.
Pruefung: Review. Nur diese Funktion liest Suchparameter.

**4. Leg alles Uebrige in die Komponente, die es braucht, und bau keinen globalen Speicher.** Eine Ausnahme braucht eine
Decision im Repo.
Beispiel: „Menue offen“ gehoert dem Menue.
Pruefung: Ein Test oder Linter ueber die Abhaengigkeiten verbietet Bibliotheken fuer globalen Zustand.

**5. Speicher nicht, was sich berechnen laesst.**
Beispiel: Die Zahl der gewaehlten Bestellungen kommt aus der Auswahl.
Pruefung: Review.

**6. Schreib Abfragen je Bereich an eine Stelle, mit einem gemeinsamen Schluesselanfang als Konstante.** Nach dem
Speichern laedt der ganze Bereich neu. Das laedt manchmal zu viel, dafuer bleibt nichts Veraltetes stehen.
Beispiel: `queries.ts` exportiert `ordersKey`. `invalidate(ordersKey)` erneuert Liste und Detail.
Pruefung: Ein Test oder Linter findet Abfragen und Schluessel ausserhalb von `queries.ts`.

**In einer nativen App** ersetzt ein beobachtbares Modell je Bereich den Query-Cache. Es wird uebergeben und ist kein
globaler Speicher. Die Regeln 2 und 3 entfallen: Seite und Filter liegen im Modell. Was einen Neustart ueberleben soll,
legt das Projekt fest. Auch der Entwurf eines Formulars liegt im Modell, als reiner Wert ohne Oberflaeche.
Beispiel: `OrdersModel` haelt Seite 2 und den Filter „offen“, `AddressModel` den getippten Text und Version 7.

## Laden, leer, veraltet

**7. Gib jeder ladenden View vier Zustaende: laedt, leer, Fehler, gefuellt.** Ein veralteter Stand zaehlt als gefuellt
mit Hinweis.
Beispiel: Die Liste der Bestellungen hat vier Faelle in ihrer Union.
Pruefung: Der Compiler und der Katalog, siehe Regel 9 in [ui-look](ui-look.md).

**8. Zeig beim ersten Laden einen Platzhalter in der Form des Inhalts, aber erst nach etwa 200 ms.** So springt nichts,
und eine schnelle Antwort flackert nicht.
Beispiel: Drei graue Zeilen statt eines Kreisels.
Pruefung: Review am Bild „laedt“.

**9. Sag bei leer, warum nichts da ist und was der Nutzer tun kann.**
Beispiel: „Noch keine Bestellungen“ mit „Bestellung anlegen“. Mit Filter „Keine Treffer“ und „Filter zuruecksetzen“.
Pruefung: Review am Bild „leer“, mit und ohne Filter.

**10. Sag bei einem Fehler, was nicht ging, biete „Erneut versuchen“ an und halt ihn in seinem Bereich.**
Beispiel: Der Verlauf laedt nicht, der Kopf der Bestellung bleibt sichtbar.
Auch ein Absturz beim Zeichnen bleibt in seinem Bereich: Um jeden Bereich liegt eine Fehlergrenze.
Beispiel: Der Verlauf stuerzt ab. Statt seiner steht dort die Meldung, der Kopf laesst sich weiter bedienen.
Kennt die Plattform keine Fehlergrenze, beendet ein Absturz die ganze App. Dort tut eine View nichts, was abstuerzen
kann.
Beispiel: Die App greift beim Zeichnen nicht ungeprueft auf den ersten Eintrag einer Liste zu, die leer sein kann.
Pruefung: Review am Bild „Fehler“ der Seite. Zu jedem Container steht fest, wo seine Fehlergrenze liegt. Ohne
Fehlergrenze findet der Linter erzwungene Zugriffe.

**11. Lass den letzten Stand mit Uhrzeit stehen, wenn ein spaeteres Lesen scheitert.** Ausnahme: Ist der Nutzer
abgemeldet oder darf er die Daten nicht mehr sehen, verschwindet der Stand sofort.
Beispiel: „Keine Verbindung, Stand von 14:02“. Nach 401 oder 403 steht nichts mehr da.
403 gilt fuer den Bereich, 401 fuer die ganze Seite: Eine Antwort genuegt, und alle Bereiche nehmen ihren Stand weg.
Nach 401 bleibt nur stehen, was der Nutzer selbst getippt hat, nach 403 auf ein Lesen nichts, siehe Regel 21 in
[ui-forms](ui-forms.md).
Pruefung: Review am Bild „veraltet“ und am Umgang mit 401 und 403.

**12. Lass den Inhalt beim Neuladen im Hintergrund stehen, ohne Platzhalter.** Beim Seitenwechsel kommt ein sichtbarer
Ladehinweis dazu, weil die Adresse schon die neue Seite nennt, in einer nativen App das Modell. Der gefuellte Zustand
hat dafuer ein eigenes Feld, der Katalog ein eigenes Bild.
Beispiel: Bis Seite 2 da ist, bleibt Seite 1 stehen, und darueber steht „Naechste Seite laedt“. Die Union traegt dafuer
`{ kind: 'filled', rows, isTurning: true }`. Die alten Zeilen behalten die Zeit, zu der sie gelesen wurden.
Sperr die Aktionen in den alten Zeilen, bis die genannte Seite da ist, auch wenn das Blaettern scheitert. Blaettern,
Filter und „Erneut versuchen“ bleiben bedienbar.
Beispiel: Die Adresse nennt schon Seite 2, zu sehen ist noch Bestellung 4711. Ihr „Stornieren“ nimmt keinen Klick an.
Bricht die Verbindung ab, bleibt das so, bis Seite 2 geladen ist oder du auf Seite 1 zurueckgehst.
Eine leere Liste hat keine Zeilen, die stehen bleiben. Wechselt der Nutzer dort den Filter, zeigt sie „laedt“ und bei
einem Fehler den Fehler.
Beispiel: Von „Keine Treffer“ wechselst du auf „Alle“. Ohne Netz steht dort der Fehler, nicht „Noch keine Bestellungen“.
Pruefung: Bild „blaettert“ im Katalog. Ein Test blaettert und sieht erst Hinweis und gesperrte alte Zeilen, dann die
neuen. Ein zweiter laesst das Blaettern scheitern und findet die alten Zeilen weiter gesperrt.

## Antworten vom Server

**13. Ersetz einen neueren Stand nie durch eine spaete Antwort.** Vergleich die Version, bevor du eine Antwort
uebernimmst, beim Lesen wie beim Speichern. Der Vergleich steht einmal, nicht je Abfrage.
Beispiel: Dein Speichern ergibt Version 8, die Antwort haengt. Inzwischen hat ein Kollege geaendert, und die Seite zeigt
Version 9. Kommt die Antwort mit Version 8 an, bleibt Version 9 stehen.
Listen haben keine gemeinsame Version. Brich dort ein laufendes Lesen ab, bevor du neu liest.
Beispiel: Seite 1 wird gerade gelesen, da stornierst du. Kommt das alte Lesen danach an, bleibt die Bestellung
storniert.
Pruefung: Ein Test haelt die Antwort auf das Speichern zurueck, bis die Seite einen neueren Stand zeigt. Ein zweiter
haelt das Lesen einer Liste zurueck, storniert und gibt es dann frei.

**14. Gib jedem Abruf ein Zeitlimit und melde dich auch ohne Netz.** Zeitlimit und Wiederholungen zusammen dauern
hoechstens etwa zehn Sekunden je Abruf. Das Neulesen nach einem Konflikt ist ein eigener Abruf. Das Zeitlimit steht an
einer Stelle, durch die jeder Abruf geht. Das Backend gibt frueher auf, siehe Regel 7 in
[transactions](transactions.md), damit sein Text ankommt.
Beispiel: Der Server antwortet nicht. Nach acht Sekunden steht „Die Bestellungen lassen sich gerade nicht laden“ da.
Ohne Netz steht es sofort da, statt dass die Seite stumm wartet.
Ausnahme: Beim Hochladen einer Datei zaehlt die Zeit ohne Fortschritt, nicht die ganze Dauer.
Beispiel: Ein Foto mit 10 MB laedt mobil eine Minute und kommt an. Stockt es acht Sekunden, steht dort der Fehler.
Pruefung: Ein Test stellt die Uhr ueber das Zeitlimit, einer meldet das Netz ab. Der Linter findet Abrufe ohne
Zeitlimit.

## Aktuell bleiben

**15. Lies neu, wenn der Nutzer in den Tab zurueckkehrt und wenn das Netz wiederkommt.** Nach Zeitplan liest nur, was
sich ohne Zutun des Nutzers aendert, und nie im verdeckten Tab.
Beispiel: Du stornierst im zweiten Tab. Zurueck im ersten steht die Bestellung als „Storniert“ da.
Gegenbeispiel: Die eigenen Lieferadressen aendert nur der Kunde. Sie brauchen keinen Zeitplan.
„Zahlung laeuft“ aus Regel 1 in [transactions](transactions.md) fragt alle drei Sekunden nach, bis die Zahlung
entschieden ist, hoechstens vierzigmal. Danach steht dort „Das dauert laenger als sonst“ mit „Noch einmal nachsehen“.
Gezaehlt wird das Nachfragen, nicht die Zeit. So verbraucht ein verdeckter Tab nichts davon.
In einer nativen App steht die sichtbare Szene an der Stelle des Tabs.
Pruefung: Ein Test verdeckt die Seite, stellt die Uhr vor und zaehlt keine Abfrage. Sichtbar kommt sofort eine. Einer
laesst die Zahlung offen und zaehlt vierzig.

**16. Sag dem Nutzer, wenn das Backend neuer ist als die Seite, und lade nie von selbst neu.** Jede Antwort nennt die
Version des Backends, siehe Regel 14 in [interface](interface.md). Die Seite kennt ihre eigene aus dem Bau.
Beispiel: Die Seite ist 1.9.0, eine Antwort nennt 1.10.0. Oben steht „Neue Version verfuegbar“ mit „Neu laden“. Mit
getipptem Text fragt der Browser vorher nach, siehe Regel 18 in [ui-forms](ui-forms.md).
Verglichen wird nach Zahlen, nicht als Text. Nach einem Rueckweg ist das Backend aelter, dann steht dort nichts.
Die HTML-Datei bekommt `Cache-Control: no-cache`. Sonst laedt der Browser die alte Seite noch einmal, und der Hinweis
bleibt.
In einer nativen App entfaellt die Regel, sie hat eigene Versionen. Dort gilt die Mindestversion aus Regel 13 in
[interface](interface.md).
Pruefung: Ein Test vergleicht 1.10.0 mit 1.9.0 in beide Richtungen. Einer antwortet erst mit einer neueren, dann mit
einer aelteren Version und sieht den Hinweis kommen und gehen.
