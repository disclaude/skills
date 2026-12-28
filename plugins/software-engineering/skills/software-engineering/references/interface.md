# Schnittstelle und Fehler

## Vertrag

**1. Leg den Vertrag als Datei ins Repo und pruef beide Seiten gegen dieselben Beispiele, sobald ein Client
ausserhalb des Repos oder in einer anderen Sprache die Schnittstelle nutzt.**
Beispiel fuer den Ausloeser: Die Oberflaeche ist in TypeScript geschrieben, das Backend in Go. Nutzt nur Go-Code im
selben Repo die Schnittstelle, genuegen die Tests ihrer Antworten.
Beispiel: `openapi.json` enthaelt eine Beispielantwort je Status. Der Test im Backend vergleicht seine Antwort
damit, der Test im Client liest sie ein.
Pruefung: Beide Tests laufen im Build. Ein Beispiel ohne Test bricht ihn.

**2. Lies im Client tolerant.** Ignorier unbekannte Felder. Ueberspring unbekannte Listeneintraege und logg
sie ohne Werte.
Beispiel: Kommt die Zahlungsart `voucher` neu dazu, zeigt ein aelterer Client die uebrigen Zahlungsarten.
Im Log steht „unbekannter Eintrag in `payment_methods`“.
Pruefung: Ein Test liest eine Antwort mit einem fremden Feld und einem fremden Eintrag.

**3. Zeig einen unbekannten Einzelwert als „Unbekannt“ und sperr die Aktionen, die davon abhaengen.**
Beispiel: Eine Bestellung mit dem neuen Status `returned` oeffnet sich, „Stornieren“ ist gesperrt.
Pruefung: Test und Story mit einem fremden Wert.

**4. Lies eine Liste streng, wenn der Client sie zurueckschreibt.** Sonst loescht das Speichern den Eintrag,
den er uebersprungen hat.
Beispiel: Die Benachrichtigungen im Profil werden als ganze Liste gespeichert. Ein unbekannter Eintrag ist
dort ein Fehler.
Pruefung: Ein Test liest dieselbe Liste mit fremdem Eintrag und erwartet den Fehler.

## Fehler

```json
{"errors": [{"field": "items[1].quantity", "message": "Die Menge muss groesser als null sein."}]}
```

**5. Melde im Fachcode benannte Fehler und mach an genau einer Stelle Status und Antwort daraus.**
Beispiel: Eine Tabelle im Eingang bildet `AlreadyShipped` auf 409 ab. Kein Handler setzt den Status selbst.
Pruefung: Ein Test geht alle benannten Fehler durch und findet zu jedem einen Status.

**6. Gib jeder Fehlerantwort dieselbe Form: eine Liste aus Feld und fertigem Text, nie leer.** Der Client zeigt
den Text unveraendert. `field` ist der Pfad im Inhalt der Anfrage, Listen zaehlen ab 0. Gehoert der Fehler zu keinem
Feld, ist es `null`.
Beispiel: `items[1].quantity` ist die Menge der zweiten Position.
Beispiel: Auch 404 liefert einen Eintrag: „Diese Bestellung gibt es nicht.“
Pruefung: Ein Test je Status auf Form und mindestens einen Eintrag.

**7. Gib keinen Code mit, ausser der Client muss anders weitermachen und der Status reicht dafuer nicht.**
Beispiel: 401 mit `"code": "second_factor_required"` neben `errors`, weil der Client dann nach dem zweiten
Faktor fragt.
Beispiel: 409 mit `"code": "version_conflict"`, nur bei einer veralteten Version. Der Client liest den Datensatz dann
neu und zeigt den neuen Stand neben der Eingabe, siehe Regel 13 in [ui-forms](ui-forms.md). Die Antwort selbst enthaelt
ihn nicht. „Schon versandt“ ist auch 409, bekommt aber keinen Code.
Pruefung: Review. Zu jedem Code gibt es eine Stelle im Client, die auf ihn reagiert.

**8. Gib bei einem unbekannten Fehler einen festen Text mit Kennung aus, die Ursache steht nur im Log.** Die
Kennung ist die der Anfrage, siehe Logging in [operations](operations.md).
Beispiel: „Etwas ist schiefgelaufen. Kennung: 7f3a9c“, Status 500.
Pruefung: Ein Test loest einen Fehler aus. Die Antwort enthaelt die Kennung und nichts von der Ursache.

**9. Waehl den Status nach dieser Tabelle.**

| Status | Wann | Beispiel |
|---|---|---|
| 200 | Normalfall, die Antwort enthaelt den neuen Stand | Bestellung gelesen oder storniert |
| 201 | angelegt, die Antwort enthaelt das Angelegte | Bestellung aufgegeben, auch beim zweiten Versuch mit derselben Kennung |
| 400 | unlesbar oder ungueltig | kaputte Kennung im Pfad oder im Inhalt, Menge null |
| 401 | nicht angemeldet | Sitzung abgelaufen, die Seite behaelt nur getippten Text, siehe Regel 21 in [ui-forms](ui-forms.md) |
| 403 | angemeldet, aber nicht erlaubt | Funktion fuer Mitarbeiter, Bestellung eines anderen Kunden |
| 403 | aendernde Anfrage von einer anderen Seite | siehe Regel 12 in [security](security.md) |
| 404 | gibt es nicht | Bestellung geloescht |
| 405 | Adresse kennt die Methode nicht | `DELETE /orders` |
| 409 | Konflikt mit dem Stand | schon versandt, schon storniert, veraltete Version (mit Code, Regel 7), Kennung schon vergeben (ohne Code) |
| 413 | Anfrage zu gross | Inhalt ueber der Obergrenze aus Regel 2 in [security](security.md), etwa 1 MB |
| 429 | zu viele Anfragen, mit `Retry-After` | zu viele Fehlversuche bei der Anmeldung |
| 503 | Zeitueberschreitung im Backend oder Datenbank nicht erreichbar | „Das hat zu lange gedauert. Bitte versuch es noch einmal.“ |
| 503 | Ausfall eines fremden Dienstes, ohne den es nicht weitergeht | „Der Paketdienst antwortet gerade nicht. Bitte versuch es spaeter noch einmal.“ |

Ein fremder Datensatz ergibt 403, nicht 404: Die Kennungen lassen sich nicht erraten. Beim Anlegen mit einer vergebenen
Kennung ist es immer 409, ob der Datensatz fremd ist oder nicht, siehe Regel 9 in [security](security.md).
„Zahlung laeuft“ aus Regel 1 in [transactions](transactions.md) ist kein Fehler: 200, beim Anlegen 201, mit
`"state": "pending"` im Inhalt. Das gilt auch, wenn der Zahlungsdienst nicht antwortet, denn die Zahlung kann trotzdem
angekommen sein.
Pruefung: Ein Test je Ausgang des Use Case, fuer die uebrigen Status je einer fuer die ganze Anwendung.

## Fachliche Aussagen

**10. Lass das Backend fertige fachliche Aussagen liefern.** Die Oberflaeche leitet nichts ab, rechnet keine
Preise und entscheidet keine Berechtigung.
Beispiel: `status: "delivered"` und `canCancel: false`. Die Oberflaeche sperrt damit nur den Knopf.
Pruefung: Review. Eine Bedingung aus mehreren fachlichen Feldern in der Oberflaeche ist ein Befund.

**11. Pruef im Formular nur zum Komfort, das Backend prueft immer selbst.**
Beispiel: Das Formular meldet eine leere Menge sofort. Dieselbe Anfrage ohne Formular ergibt 400.
Pruefung: Der Test je Regel geht am Formular vorbei an die Schnittstelle.

**12. Form in der Oberflaeche nur um: Datum, Zahl, Text.**
Beispiel: Aus `2027-05-03T04:12:00Z` wird „vor 5 Minuten“.
Pruefung: Review der Funktionen, die Daten fuer die Anzeige wandeln.

Arbeitet eine App ohne Netz mit eigener Datenbank, liegt ihre Fachlogik in einem Kern ohne UI-Code. Die
Regeln 10 bis 12 gelten dann zwischen Kern und Oberflaeche. Ein Architekturtest prueft die Importe.

## Aenderungen

**13. Aender Vertrag, Server und Client im selben Pull Request, ueber Repo-Grenzen in zusammengehoerenden.** Der Client
kennt einen neuen Wert, bevor das Backend ihn ausliefert. Aeltere Clients fangen die Regeln 2 und 3 auf.
Beispiel: Das Backend bekommt den Status `returned`. Derselbe Pull Request ergaenzt Schema und Beschriftung in der
Oberflaeche.
Entfernen, Umbenennen und ein neues Pflichtfeld in der Anfrage gehen nur in Schritten. Ein offener Tab laeuft nach dem
Deploy mit altem Code weiter, eine App monatelang. Das Backend lehnt unbekannte Felder in der Anfrage mit 400 ab. Ein
neuer Client muss aber auch am vorigen Backend laufen, siehe Regel 5 in [delivery](delivery.md):

| Version | Backend | Client |
|---|---|---|
| 1 | kennt altes und neues Feld, liefert beide, verlangt keins von beiden allein | nutzt das alte |
| 2 | wie 1 | nutzt nur das neue |
| 3, fruehestens | kennt nur noch das neue und verlangt es, wenn es Pflicht ist | wie 2 |

Beispiel: `note` wird zu `comment`. Schickte schon der Client aus Version 1 `comment`, bekaeme er nach dem Rueckweg 400.
Auch ein neues freiwilliges Feld schickt der Client deshalb erst eine Version, nachdem das Backend es annimmt.
Mit einer App gibt es Version 3 erst, wenn das Backend eine Mindestversion verlangt. Die App schickt ihre Version von
Anfang an mit. Eine aeltere bekommt 400 mit „Bitte aktualisiere die App.“ und zeigt den Text wie jeden Fehler.
Pruefung: Die Tests aus Regel 1, sonst Review. Eine Aenderung an nur einer Seite ist ein Befund, ausser bei diesen
Schritten. Solange beide Felder gelten, hat das Backend einen Test je Feld.

**14. Nenn in jeder Antwort die Version des Backends.** So merkt eine offene Seite, dass es eine neuere gibt, siehe
Regel 16 in [ui-data](ui-data.md). Es ist die Version aus Regel 5 in [operations](operations.md).
Beispiel: `App-Version: 1.9.0`, auch bei 401, 404 und 500.
Seite und Backend tragen dieselbe Version, weil sie zusammen ausgeliefert werden. Kommen sie getrennt, nennt das Backend
die neueste Version der Seite.
Pruefung: Ein Test ruft eine gueltige und eine unbekannte Adresse auf und liest beide Male den Kopf.
