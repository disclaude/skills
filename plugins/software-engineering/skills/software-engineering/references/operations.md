# Jobs, Logging, Konfiguration, Meldungen

## Jobs und Nachrichten

**1. Markier etwas erst nach gelungener Verarbeitung als erledigt und mach doppelte Zustellung unschaedlich.**
Beispiel: Die Nachricht „Zahlung eingegangen“ wird erst nach dem Commit geloescht. Kommt sie noch einmal,
findet der Vorgang ihre Kennung und aendert nichts.
Nimmt der Empfaenger keine Kennung an, an der er die Wiederholung erkennt, ist doppelt besser als gar nicht.
Beispiel: Der Job verschickt die Mail und markiert sie erst danach. Stuerzt er dazwischen ab, kommt sie zweimal an.
Pruefung: Ein Test laesst die Verarbeitung scheitern, die Nachricht bleibt. Ein zweiter stellt sie doppelt zu.

**2. Wiederhol mit wachsendem Abstand und Obergrenze und mach den Fehler danach sichtbar.**
Beispiel: Eine Mail wird nach 1, 5 und 30 Minuten erneut versucht. Danach steht sie auf `failed`, eine
Fehlerzeile im Log nennt ihre Kennung, und ein Mensch bekommt eine Meldung nach Regel 11.
Pruefung: Ein Test mit gestellter Uhr zaehlt die Versuche und findet den Endzustand.

**3. Lass Jobs mit der Anwendung starten und enden.**
Beispiel: Beim Beenden nimmt der Job nichts Neues an und schliesst das Laufende ab.
Pruefung: Ein Test beendet die Anwendung waehrend eines Laufs.

**4. Halt zwei Instanzen mit einer Sperre in der Datenbank auseinander.**
Beispiel: Der Job reserviert eine Mail in einer kurzen Transaktion mit `FOR UPDATE SKIP LOCKED` und einer
Frist, verschickt sie danach und haelt das Ergebnis fest. Eine Sperre im Speicher reicht nicht.
Pruefung: Ein Test startet den Job zweimal gleichzeitig und zaehlt eine Mail.

## Logging

**5. Logg strukturiert, eine Zeile je Anfrage mit Kennung, Dauer und Status.** Jeder Startschritt bekommt eine
eigene Zeile, die erste nennt Version und Commit. Lokal stehen beide auf `dev`.
Beispiel: `{"msg":"request","request_id":"7f3a9c","status":409,"duration_ms":12}`
Beispiel: `{"msg":"starting","version":"1.8.0","commit":"6a43207"}`
Ausnahme: `/healthz` und `/healthz/full` aus Regel 13 duerfen fehlen, solange die Antwort Erfolg meldet.
Pruefung: Ein Test schickt eine Anfrage und liest genau eine Zeile mit den drei Feldern. Einer
startet die Anwendung und findet Version und Commit in der ersten Zeile.

**6. Logg einen Fehler einmal, dort, wo er behandelt wird, mit Ursache.**
Beispiel: Das Repository reicht ihn mit Kontext weiter. Erst die Stelle, die 500 daraus macht, loggt ihn.
Pruefung: Review. Loggen und Weiterreichen an derselben Stelle ist ein Befund.

**7. Halt Personendaten, Geheimnisse und Request-Inhalte aus dem Log.** Eine Ausnahme braucht eine Decision mit
Loeschfrist.
Beispiel: `order_id` statt der Mailadresse des Kunden.
Logg auch Fehlertexte der Datenbank nicht ungeprueft, sie koennen Werte der Zeile enthalten.
Beispiel: PostgreSQL nennt bei einer doppelten Mailadresse im Detail `Key (email)=(kim@example.org) already exists`.
Logg den Namen des Constraints und lass das Detail weg.
Pruefung: Ein Test schickt auffaellige Werte und sucht sie im Log, auch nach einem verletzten Constraint.

## Konfiguration

**8. Lies die Konfiguration an einer Stelle und pruef sie beim Start vollstaendig.**
Beispiel: Fehlen `DATABASE_URL` und `MAIL_HOST`, nennt der Abbruch beide Namen, nie einen Geheimwert.
Pruefung: Ein Test startet mit leerer Konfiguration.

**9. Brich bei einer unbekannten Umgebung ab, statt auf eine andere zurueckzufallen.**
Beispiel: `ENV=prdo` startet nicht als Entwicklungsumgebung.
Pruefung: Ein Test startet mit einem unbekannten Namen.

**10. Halt Werte einer Installation aus dem Quellcode, auch aus Tests, Beispieldaten und Kommentaren.** Sie kommen aus
der Konfiguration, Geheimnisse aus dem Geheimnisspeicher der Plattform. Siehe auch Regel 3 in [security](security.md).
Beispiel: Im Code steht `BASE_URL`, in Tests `shop.example.com`, nie der echte Hostname.
Pruefung: Review. Ein echter Hostname oder eine echte Kontokennung im Code ist ein Befund.

## Meldungen und Pruefung von aussen

**11. Meld einem Menschen, was endgueltig gescheitert ist: Jobs nach dem letzten Versuch und unbekannte Fehler mit
Status 500.** Der Weg ist derselbe wie bei der Kostengrenze, siehe Regel 10 in
[external-services](external-services.md), ohne andere Vorgabe eine Mail. Gleiche Fehler meldest du hoechstens einmal je
Stunde. Gleich sind sie bei gleicher Art und gleicher Stelle, nicht bei gleichem Text.
Beispiel: Das Stornieren scheitert 300-mal in zehn Minuten mit demselben Fehler. Eine Mail nennt Fehler, Route und
Kennung der ersten Anfrage. Die naechste kommt nach einer Stunde und nennt die Zahl dazwischen.
Der Betreff nennt Dienst, Version und Commit, so ist klar, ob der Fehler mit dem letzten Update kam.
Beispiel: „shop 1.8.0 (6a43207): Stornieren fehlgeschlagen“
Personendaten stehen nicht darin (Regel 7). Die Meldung geht direkt an den Mailserver, nicht ueber die Ausgangstabelle,
denn vielleicht ist gerade die Datenbank ausgefallen. Scheitert sie selbst, steht das nur im Log.
Pruefung: Ein Test loest denselben Fehler zweimal aus und findet eine Mail, nach einer gestellten Stunde die zweite. In
einem anderen lehnt der Mailserver ab: Es gibt eine Logzeile und keinen weiteren Versuch.

**12. Schreib je Lauf eines Jobs eine Logzeile und halt den letzten Erfolg in der Datenbank fest.** Liegt er laenger als
zwei Abstaende zurueck, ist der Job ueberfaellig, und `/healthz/full` aus Regel 13 meldet es. So faellt auch ein
Zeitgeber auf, der gar nicht mehr laeuft, denn er kann sich nicht selbst melden.
Beispiel: Der naechtliche Job lief zuletzt vor 49 Stunden. `/healthz/full` antwortet mit 503, den Namen nennt das Log.
Ein neuer Job beginnt mit dem Zeitpunkt, zu dem er dazukam. Sonst waere er sofort ueberfaellig.
Pruefung: Ein Test stellt die Uhr zwei Abstaende und eine Minute vor, ohne dass der Job laeuft, und bekommt 503.

**13. Trenn „antwortet“ von „funktioniert“.** Fremde Dienste prueft keine der beiden Adressen.

| Adresse | Antwortet mit 503, wenn | Wer sie aufruft |
|---|---|---|
| `/healthz` | nie, sie sagt nur, dass die Anwendung antwortet | Proxy, Healthcheck des Containers |
| `/healthz/full`, bei jedem Dienst mit Datenbank | die Datenbank nicht in zwei Sekunden antwortet oder ein Job ueberfaellig ist | nur die Pruefung von aussen |

Fragte `/healthz` die Datenbank ab, naehme der Proxy die Anwendung bei deren Ausfall heraus, und der Nutzer saehe seine
Fehlerseite statt des Textes zu 503.
Beispiel: Die Datenbank ist weg. `/healthz` antwortet weiter mit 200, `/orders` mit 503 und Text, `/healthz/full` mit
503.
Beide Routen sind oeffentlich und sagen es ausdruecklich, siehe Regel 1 in [security](security.md). `/healthz/full`
nennt nach aussen keine Einzelheiten, die stehen im Log. Das Ergebnis gilt zehn Sekunden, auch fuer gleichzeitige
Aufrufe. So belastet niemand mit vielen Aufrufen die Datenbank.
Pruefung: Ein Test trennt die Datenbank und bekommt von `/healthz` 200, von `/healthz/full` 503 ohne Einzelheiten. Einer
ruft `/healthz/full` hundertmal auf und zaehlt eine Abfrage.

**14. Lass jeden Dienst mit echten Nutzern von aussen pruefen.** Das Werkzeug waehlt das Projekt. Es laeuft nicht auf
demselben Server, ruft `/healthz/full`, ohne Datenbank `/healthz`, ueber die oeffentliche Adresse auf und meldet selbst.
Beispiel: Der Server ist aus. Er kann keine Mail mehr schicken, die Pruefung von aussen schon.
Einen Ausfall der Datenbank meldet nur sie, denn 503 ist nach Regel 11 kein unbekannter Fehler.
Pruefung: Den Dienst einmal anhalten und einmal nur die Datenbank, beide Male kommt die Meldung an.
