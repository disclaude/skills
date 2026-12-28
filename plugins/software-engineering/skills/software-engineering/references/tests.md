# Tests

Gilt immer. Fuer Browser, Bausteine und native Apps kommt [tests-ui](tests-ui.md) dazu.

**1. Pruef das Backend mit Integrationstests durch die Schnittstelle gegen die echte Datenbank.** Vorerst gibt es
dort nur diese Art: Menschen verstehen sie am leichtesten, dafuer dauert der Lauf laenger.
Beispiel: `POST /orders/{id}/cancel`, danach Antwort und gespeicherten Stand pruefen.
Pruefung: Review. Je Ausgang des Use Case gibt es einen solchen Test.

**2. Schreib im Backend keinen Unit-Test, ohne ihn vorher einzeln mit dem User zu besprechen.** Das gilt auch fuer
verzweigte Fachregeln. Pruefende Tests nach Regel 5 brauchen keine Absprache.
Beispiel: Die Rabattstaffel pruefst du ueber `POST /orders`, je Grenzwert eine Bestellung.
Ausserhalb des Backends pruefst du reine Funktionen nur, wo eine Regel es verlangt:

- die Uebersetzung in `model.ts`, immer und gegen dieselben Beispieldaten wie der Katalog
- Lesen, Schreiben und Suchen eines fachlichen Felds, siehe [ui-fields](ui-fields.md)
- die Anzeige von Betraegen, siehe Regel 6 in [ground-rules](ground-rules.md)
- den Vergleich der Version, siehe Regel 16 in [ui-data](ui-data.md)
- gemeinsame Helfer zum Lesen an der Grenze und den Helfer fuer neue Kennungen, siehe SQLite in [database](database.md)
- in einer App ohne Netz verzweigte Fachregeln in ihrem Kern

Der Helfer fuer Kennungen braucht auch in einem Cloudflare Worker keine Absprache. Fuer Bausteine gilt Regel 2 in
[tests-ui](tests-ui.md).
Beispiel: `toOrderRow` macht aus einer stornierten Bestellung genau den Inhalt, den `states.ts` fuer „storniert“ nennt.
Ein Schema bekommt keinen eigenen Test. Antworten laufen im Test der Uebersetzung hindurch, Eingaben prueft der
Integrationstest.
Beispiel: Der Test von `toOrderRow` liest die Antwort erst mit `orderSchema`. `tolerantList` hat einmal einen Test,
nicht je Liste.
Pruefung: Review. Zu jedem Unit-Test im Backend nennt der Pull Request die Absprache.

**3. Lass jeden Test seine Daten selbst anlegen und parallel laufen.**
Beispiel: Jeder Test legt einen eigenen Kunden an und sucht nur nach dessen Bestellungen.
Pruefung: Die Tests laufen parallel und in zufaelliger Reihenfolge.

**4. Stell die Zeit, wart sie nie ab, auch nicht im Browser.** Auf ein Ereignis darfst du mit einer Obergrenze warten.
Beispiel: `clock.advance(days(7))` statt `sleep`. Die Uhr kommt von aussen, siehe Regel 8 in
[ground-rules](ground-rules.md).
Beispiel: Die Seite liest alle 30 Sekunden neu. Der Browsertest stellt ihre Uhr 30 Sekunden vor und wartet dann, bis der
neue Eintrag erscheint.
Pruefung: Linter verbietet `sleep` und jede andere feste Wartezeit in Tests.

**5. Mach aus jeder pruefbaren Regel einen Test oder Lint, der belegt, dass er etwas geprueft hat.**
Beispiel: Der Architekturtest scheitert, wenn er weniger Vorgaenge findet als erwartet.
Der Linter gilt immer. Eigene Architekturtests kommen dazu, sobald es ein zweites Fachgebiet gibt.
Beispiel: Neben `order` entsteht `stock`. Jetzt prueft ein Test auch, was der Linter nicht sieht.
Ein Test fuer Gleichzeitigkeit muss ohne die Sperre rot werden. Viele Anfragen auf einmal treffen die Luecke nur
zufaellig.
Beispiel: Der Test versendet die Bestellung in einer eigenen offenen Transaktion, startet das Stornieren und
schliesst sie erst ab, wenn die Datenbank das Stornieren als wartend meldet. Ohne Sperre waere die versandte
Bestellung danach storniert.
Haelt der Test die Sperre selbst, sperrt er nicht staerker als noetig. Sonst wartet schon ein anderer Schritt des
Vorgangs, und der Test bleibt ohne die Sperre im Code gruen.
Beispiel: Der Vorgang sperrt das Fahrzeug und fuegt ein Lieferfenster ein. Die Sperre im Test haelt nur das
Sperren auf, nicht auch das Einfuegen.
Pruefung: Einmal gegen die Regel verstossen, etwa die Sperre entfernen, und den Test rot sehen.

**6. Lass vor dem Merge alle Tests laufen, auch die langsamen.** Ein voller Lauf auf dem Endstand genuegt.
Beispiel: Nach dem letzten Commit des Pull Requests laeuft der Pruefbefehl einmal ganz.
Ausnahme bei knappen Minuten oder wenn der warme Lauf ueber fuenf Minuten dauert: Teure Tests duerfen aus dem Lauf auf
dem Branch in einen eigenen Pruefbefehl, etwa Race-Detector, Browser oder Fenster einer App. Dann gilt beides:

- **Vor dem Merge** jedes fertigen Features laeuft er auf dem Endstand. Der Pull Request nennt Ergebnis und Commit.
  Passt der Commit nicht zum letzten Stand, wird nicht gemergt.
- **Einmal im Monat** laeuft er als eigener Workflow auf dem Default-Branch. Rot heisst: Der ausgelieferte Stand hat
  einen Fehler. Jemand sieht ihn am selben Tag an.

Beispiel: „`check-slow` gruen auf 6a43207“. Danach kommt noch ein Commit, also laeuft er noch einmal.
Preis: Zwischen den Laeufen bemerkt die CI solche Fehler nicht, und den Merge ohne den vollen Lauf sperrt nichts
Technisches.
Pruefung: Review. Jeder Test laeuft in der CI, ein verschobener im Lauf des Monats. Der genannte Commit ist der letzte
des Pull Requests.

**7. Mock nicht.** Nimm keine Mock-Bibliothek, kein `verify` und ohne Absprache keinen Ersatz fuer eigenen Code. Was du
ersetzen darfst, steht in den Regeln 13 und 14 und, fuer die Oberflaeche, in Regel 3 in [tests-ui](tests-ui.md).
Beispiel: Der Test fuer `CancelOrderUsecase` nutzt das echte `OrderRepository` mit echter Datenbank, kein
`FakeOrderRepository`.
Pruefung: Linter oder ein Test ueber die Abhaengigkeiten verbietet Mock-Bibliotheken.

**8. Pruef alles auf seiner Ebene.** Was eine Ebene tiefer geprueft ist, prueft der Browser nicht noch einmal.

| Ebene | Was dort hingehoert | Beispiel |
|---|---|---|
| Reine Funktion | was Regel 2 aufzaehlt, im Backend nur nach Absprache | `toOrderRow(order, now)` |
| Baustein | was ein Baustein selbst entscheidet oder sich merkt | Eingabe bleibt bei neuem Serverstand |
| Container | spaete Antwort, 503, verlorene Antwort, kein Netz, anderer Datensatz, Verlassen, Sitzung abgelaufen, neue Version | auf den Konflikt folgt ein 503 |
| Integration | alles Fachliche, durch die Schnittstelle mit echter Datenbank, parallel | Sortieren nach jeder Spalte |
| Gebaute Seite | Links, Sprachen und Titel der Seiten, die der Bau erzeugt | ein Link ohne Ziel |
| Browser | ein Test je Hauptweg, dazu Layout, Fokus nach einem Seitenwechsel, verdeckter Tab | anmelden und stornieren |

Baustein, Container und Browser regelt [tests-ui](tests-ui.md), auch fuer native Apps.
Pruefung: Review. Ein Browsertest zu etwas, das eine Ebene tiefer geprueft ist, ist ein Befund.

**9. Behandle einen wackligen Test als Fehler: Beheb oder entfern ihn sofort.** Ein zweiter Lauf, der gruen wird,
behebt nichts.
Beispiel: Der Test zum Stornieren ist rot und ohne Aenderung am Code wieder gruen. Du suchst die Ursache, bevor du
weiterarbeitest.
Pruefung: Review. Die CI wiederholt rote Tests nicht von selbst.

**10. Lass beim Arbeiten nur die betroffenen Tests laufen.**
Beispiel: Du aenderst das Stornieren und laesst dabei nur die Tests zu `order` laufen.
Pruefung: Review.

**11. Lass keinen Test im selben Lauf der CI zweimal laufen.** Wie lange Tests dauern, misst du dort: an den Minuten von
GitHub Actions oder der Laufzeit der Jobs in Gitea. Die Zielzeit fuer den ganzen Lauf steht in Regel 14 im Skill `ci`.
Beispiel: Ein Lauf mit zusaetzlicher Pruefung ersetzt den normalen Lauf, statt ihn zu wiederholen.
Pruefung: Review. Kein Test steht in der CI in zwei Schritten.

**12. Lass den Pruefbefehl jede Art von Test aufrufen, auch die im Browser.** Kann er das nicht, etwa weil der Browser
ein eigenes Image braucht, hat sie einen eigenen Pruefbefehl. README und CI nennen ihn als Pflicht vor dem Merge.
Beispiel: `check` laeuft ohne Browser, `check:browser` startet die Browsertests. Die CI ruft beide auf.
Nach der Ausnahme in Regel 6 ruft sie den teuren nur im Lauf des Monats auf. Vor dem Merge startet ihn, wer mergen will.
Pruefung: Ein Test sucht Testbefehle, die in keinem Pruefbefehl stehen.

## Ersatz im Test

**13. Ersetz ohne Rueckfrage nur fremde Dienste, die sich nicht lokal starten lassen.** An der Aussengrenze steht dann
ein von Hand geschriebener Ersatz, der sich wie der Dienst verhaelt. Der Test prueft den Stand danach, nicht die
Aufrufe.
Beispiel: `FakePaymentProvider` merkt sich Zahlungen und fuehrt eine mit gleichem Schluessel nur einmal aus. Einen
Objektspeicher oder Mailserver startest du dagegen wirklich.
Pruefung: Review. Ein Ersatz fuer einen Dienst, der lokal startet, ist ein Befund.

**14. Ersetz ein Repository nur, wenn der User diesem einen Fall zugestimmt hat.** Halt an und nenn ihm:

- welchen Test du schreiben willst
- warum der Integrationstest dafuer nicht reicht
- welche Fehler der Ersatz verdecken kann

Nach dem Ja bekommt nur dieses Repository ein Interface und einen von Hand geschriebenen Ersatz. Der Grund steht in
einer Decision des Repos.
Beispiel: Die Preisberechnung hat 300 Kombinationen. `PriceRepository` bekommt ein Interface, `OrderRepository`
bleibt eine Klasse.
Pruefung: Review. Zu jedem Ersatz fuer ein Repository gibt es eine Decision.

**15. Zaehl Aufrufe nur, wenn die Zahl selbst das Ergebnis ist.** Das ist sie bei Kosten, Limits und „nur einmal
abschicken“, auch in einer nativen App. Reihenfolge und Argumente der Aufrufe pruefst du nie.
Beispiel: Zweimal dieselbe Uebersetzung ergibt einen Aufruf beim Dienst. Dass `save` vor `send` lief, prueft kein Test.
Pruefung: Review. Zu jeder gezaehlten Zahl steht fest, was ein Aufruf zu viel anrichtet.

## Fehler, Umbau, Migration

**16. Schreib zu einem Fehler zuerst den Test, der ihn zeigt, und beheb ihn dann.**
Beispiel: Eine stornierte Bestellung laesst sich noch einmal stornieren. Der Test dazu ist rot, nach der Behebung gruen.
Pruefung: Review. Der Pull Request nennt den Test. Ohne die Behebung ist er rot.

**17. Bau vorhandenes Verhalten nur um, wenn vorher ein Test genau dieses Verhalten gegen die echte Komponente
prueft.** Fehlt er, schreibst du ihn auf dem alten Code und legst ihn in einem eigenen Commit davor. Nach dem Umbau
laeuft er unveraendert gruen.
Beispiel: Du schreibst die Abfrage hinter dem Stornieren neu. Vorher haelt ein Test die Sperre und sieht das Stornieren
warten. Ein Test, der nur einmal storniert, bliebe auch ohne die Sperre gruen.
Pruefung: Review. Ein Test, der sich im selben Commit wie der Umbau aendert, ist ein Befund, eine gesunkene Abdeckung
auch.

**18. Pruef eine Migration, die vorhandene Zeilen aendert, an Zeilen im alten Stand.** Der Test migriert bis vor diese
Migration, legt Zeilen an, fuehrt sie aus und prueft die Zeilen. Eine leere Datenbank zeigt keinen Fehler darin.
Beispiel: Migration 3 fuellt `delivery_address` aus `address`. Der Test legt nach Migration 2 eine Bestellung mit
„Lindenweg 4“ an und findet sie nach Migration 3 in der neuen Spalte.
Er nennt beide Staende fest, nicht „den neuesten“, sonst prueft er spaeter etwas anderes. Ist die Migration in
Produktion gelaufen, darf er weg.
Pruefung: Review. Zu jedem `UPDATE` in einer neuen Migration gibt es einen solchen Test. Ohne das `UPDATE` ist er rot.
