# Externe Dienste

## Vor dem ersten Aufruf

**1. Schreib einen Steckbrief des Dienstes als Decision ins Repo.** Er ist Pflicht vor jedem neuen Dienst.

| Feld | Beispiel: Uebersetzungsdienst fuer Produkttexte |
|---|---|
| Zweck | Use Case „Produkt in anderer Sprache anzeigen“ |
| Daten | Produkttexte, keine Personendaten |
| Noetige Aktualitaet | nur nach geaendertem Text |
| Kosten | je Anfrage, je Menge, Egress: hier nur je Zeichen |
| Limits | Anfragen und Zeichen je Zeitraum, mit Quelle und Datum |
| Erwartete Menge | normal 20 Texte am Tag, schlimmstenfalls alle 5.000 auf einmal |
| Bei Limit oder Ausfall | Der Text erscheint in der Originalsprache. |
| Speichern erlaubt? | ja, mit Fundstelle in den Nutzungsbedingungen |

Pruefung: Review. Ein neuer Client ohne Steckbrief ist ein Befund.

**2. Waehl die Art des Zugriffs nach der noetigen Aktualitaet.**

| Art der Daten | Zugriff | Beispiel |
|---|---|---|
| Gleiche Eingabe, gleiches Ergebnis | einmal holen, dauerhaft speichern, nur bei geaenderter Eingabe neu | Uebersetzung |
| Bestand, der sich langsam aendert | nach Zeitplan in die eigene Datenbank, die Oberflaeche liest nur dort | Katalog des Lieferanten |
| Muss jetzt stimmen | bei Bedarf live, kein Zwischenspeicher als Wahrheit | Zahlung, Verfuegbarkeit |

Pruefung: Ein Test zaehlt Aufrufe am Ersatz, siehe Regel 15 in [tests](tests.md). Zweimal dieselbe Uebersetzung ergibt
einen, eine Seite mit Katalogdaten keinen.

## Client

**3. Bau je Anbieter einen eigenen Client und lass dessen Typen dort enden.**
Beispiel: `ParcelClient` gibt `Shipment` zurueck. Die Feldnamen des Paketdienstes kommen sonst nirgends vor.
Pruefung: Architekturtest. Nur der Client importiert die Bibliothek und die Typen des Anbieters.

**4. Setz fuer jeden Aufruf ein Zeitlimit.**
Beispiel: Verbindung und Antwort haben je eine Grenze, gesetzt an einer Stelle im Client.
Wartet ein Nutzer auf den Aufruf, zaehlt sein Zeitlimit zu den sechs Sekunden aus Regel 7 in
[transactions](transactions.md).
Beispiel: Die Pruefung einer Adresse beim Paketdienst hat drei Sekunden. Dauert sie laenger, gilt „Paketdienst nicht
erreichbar“.
Pruefung: Ein Test mit einem Ersatz, der nie antwortet. Das Review rechnet die Fristen zusammen.

**5. Wiederhol nur, was gefahrlos doppelt laufen darf. Alles andere braucht einen eindeutigen Schluessel.**
Beispiel: Eine Zahlung schickt bei jedem Versuch denselben Schluessel mit und wird nur einmal ausgefuehrt.
Pruefung: Ein Test laesst den ersten Versuch nach der Annahme abbrechen und findet eine Zahlung.

**6. Plan den Ausfall als Ausgang des Use Case.**
Beispiel: „Paketdienst nicht erreichbar“ steht neben „angemeldet“ und „Adresse ungueltig“.
Pruefung: Test wie fuer jeden Ausgang, Story nach Regel 8 in [use-cases](use-cases.md).

## Abruf nach Zeitplan

**7. Zeig den Stand der Daten und gib einen Knopf fuer den sofortigen Abruf.**
Beispiel: „Katalog vom 3. Mai, 4:12 Uhr“ und „Jetzt einlesen“, gesperrt, solange ein Abruf laeuft.
Pruefung: Story je Zustand: aktuell, laeuft, gescheitert.

**8. Speicher letzten und naechsten Abruf in der Datenbank und verschieb den naechsten zufaellig.** Ein
Neustart oder Deploy loest keinen Abruf aus.
Beispiel: Einmal je Woche plus 0 bis 24 Stunden, nach jedem Abruf neu gezogen.
Pruefung: Ein Test startet die Anwendung zweimal und zaehlt keinen Aufruf.

**9. Frag nach 429 nicht vor dem genannten Zeitpunkt erneut und lass die alten Daten stehen.**
Beispiel: `Retry-After: 3600` setzt den naechsten Abruf auf fruehestens eine Stunde spaeter.
Pruefung: Ein Test mit gestellter Uhr. Vor dem Zeitpunkt kein Aufruf, der Katalog bleibt lesbar.

## Kosten

**10. Miss und speicher den Verbrauch und stopp den Dienst an einer Obergrenze.** Er bleibt aus, bis ein Mensch ihn
freigibt.
Beispiel: Abgerechnete Zeichen je Lauf stehen in der Datenbank. Ist die Monatsgrenze erreicht, gilt der
Ausgang fuer Limit oder Ausfall aus dem Steckbrief.
Pruefung: Ein Test setzt den Verbrauch knapp unter die Grenze. Der naechste Aufruf unterbleibt, auch nach
einem Neustart, bis zur Freigabe.

**11. Ruf aus Tests und Entwicklungsumgebungen nie den echten Dienst auf.**
Beispiel: Dort laeuft ein Ersatz mit festen Antworten. Den echten Zugang kennt nur die Produktion.
Pruefung: Ein Test startet jede andere Umgebung und findet den Ersatz.
