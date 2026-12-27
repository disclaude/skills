# Jobs, Logging, Konfiguration

## Jobs und Nachrichten

**1. Markier etwas erst nach gelungener Verarbeitung als erledigt und mach doppelte Zustellung unschaedlich.**
Beispiel: Die Nachricht „Zahlung eingegangen“ wird erst nach dem Commit geloescht. Kommt sie noch einmal,
findet der Vorgang ihre Kennung und aendert nichts.
Pruefung: Ein Test laesst die Verarbeitung scheitern, die Nachricht bleibt. Ein zweiter stellt sie doppelt zu.

**2. Wiederhol mit wachsendem Abstand und Obergrenze und mach den Fehler danach sichtbar.**
Beispiel: Eine Mail wird nach 1, 5 und 30 Minuten erneut versucht. Danach steht sie auf `failed`, und eine
Fehlerzeile im Log nennt ihre Kennung.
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
eigene Zeile.
Beispiel: `{"msg":"request","request_id":"7f3a9c","status":409,"duration_ms":12}`
Ausnahme: `/healthz` darf fehlen, solange die Antwort Erfolg meldet. Fehlschlaege stehen im Log.
Pruefung: Ein Test schickt eine Anfrage und liest genau eine Zeile mit den drei Feldern.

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
