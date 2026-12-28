# Bibliotheken

**1. Nimm erst die Standardbibliothek, dann Vorhandenes, dann eine neue Abhaengigkeit.**
Beispiel: Zwei Listen zu verbinden braucht kein Paket.
Pruefung: Review jeder neuen Zeile in der Datei der Abhaengigkeiten.

**2. Lass den User jede neue Abhaengigkeit waehlen, bevor du sie einbaust.** Nenn ihm Kandidaten, deinen Vorschlag und
den Grund: Zweck, Alternative, Pflegezustand, Lizenz. Ohne seine Wahl kommt sie weder in den Code noch in einen Skill.
Was ein Sprach-Skill festlegt, ist schon gewaehlt.
Beispiel: „Fuer Betraege je Waehrung `money-lib` oder `cash-kit`. Ich schlage `money-lib` vor: letzte Version vor zwei
Monaten, MIT. Selbst gebaut waeren es rund 300 Zeilen mit Tabellen.“
Der Pull Request haelt die Wahl in drei Saetzen fest, ein Framework braucht eine Decision.
Pruefung: Review. Eine neue Zeile in der Datei der Abhaengigkeiten ohne genannte Wahl des Users ist ein Befund.

**3. Halt Frameworks am Rand, Fachregeln kennen keins.** Siehe Regel 3 in [backend-layers](backend-layers.md).
Beispiel: `CancellationRules` importiert weder Webserver noch Datenbank noch Dependency Injection.
Pruefung: Architekturtest auf die Importe der Fachregeln.

**4. Schreib Versionen exakt, leg die Lock-Datei ins Repo und lass Updates gesammelt von einem Bot kommen.**
Beispiel: `1.2.3` statt `^1.2`. Einmal je Woche kommt ein Pull Request mit allen Updates.
Die CI installiert nur, was in der Lock-Datei steht, und scheitert, wenn sie nicht passt:

| Sprache | Lock-Datei | So installiert die CI |
|---|---|---|
| TypeScript | `package-lock.json` | `npm ci`, nie `npm install` |
| Go | `go.sum` | der gewoehnliche Aufruf, Go aendert `go.mod` beim Bauen nicht selbst |
| Swift | `Package.resolved` | `swift build --force-resolved-versions` |
| Java mit Maven | keine | Exakte Versionen in `pom.xml` und die Regel `banDynamicVersions` ersetzen sie nur zum Teil. |

Maven haelt keine Pruefsummen im Repo fest. Tauscht jemand ein Paket unter derselben Version aus, faellt das nicht auf.
Neue Versionen uebernimmt der Bot fruehestens drei Tage nach dem Erscheinen. Fuer Sicherheitsupdates gilt Regel 5.
Ausnahme: Actions in der CI, dort gilt Regel 8 im Skill `ci`, falls vorhanden.
Pruefung: Ein Test oder Linter bricht bei einem Bereich. Die CI scheitert, wenn die Lock-Datei fehlt oder nicht passt.

**5. Spiel Sicherheitsupdates sofort ein, jedes in einem eigenen Pull Request des Bots.** Der Wochentakt aus Regel 4
gilt fuer sie nicht.
Beispiel: Am Dienstag erscheint die Korrektur fuer den Webserver. Der Bot legt sofort einen eigenen Pull Request an.
Pruefung: Review der Einstellungen des Bots. Sicherheitsupdates sind eingeschaltet und weder an den Wochentakt noch an
die Wartezeit gebunden.
