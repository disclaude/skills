# Bibliotheken

**1. Nimm erst die Standardbibliothek, dann Vorhandenes, dann eine neue Abhaengigkeit.**
Beispiel: Zwei Listen zu verbinden braucht kein Paket.
Pruefung: Review jeder neuen Zeile in der Datei der Abhaengigkeiten.

**2. Begruende eine neue Abhaengigkeit mit Zweck, Alternative, Pflegezustand und Lizenz.** Drei Saetze im Pull
Request genuegen, ein Framework braucht eine Decision.
Beispiel: „`money-lib` rundet Betraege je Waehrung. Selbst gebaut waeren es rund 300 Zeilen mit Tabellen.
Letzte Version vor zwei Monaten, MIT.“
Pruefung: Review.

**3. Halt Frameworks am Rand, Fachregeln kennen keins.**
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
Neue Versionen uebernimmt der Bot fruehestens drei Tage nach dem Erscheinen, Sicherheitsupdates sofort.
Ausnahme: Actions in der CI, dort gilt Regel 8 im Skill `ci`, falls vorhanden.
Pruefung: Ein Test oder Linter bricht bei einem Bereich. Die CI scheitert, wenn die Lock-Datei fehlt oder nicht passt.

**5. Spiel Sicherheitsupdates sofort ein und pruef das ausgelieferte Image jeden Tag auf bekannte Luecken.** Der
Wochentakt aus Regel 4 gilt fuer sie nicht. Eine Luecke wird oft erst bekannt, wenn das Image laengst laeuft.
Beispiel: Am Dienstag erscheint die Korrektur fuer den Webserver. Der Bot legt sofort einen eigenen Pull Request an.
Der Lauf prueft die Version, die gerade ausgeliefert ist, keinen neuen Bau. Neue Funde meldet er per Mail wie Regel 11
in [operations](operations.md), bekannte nicht noch einmal.
Beispiel: Gestern gab es zwei Funde, heute drei. Die Mail nennt nur den dritten.
Pruefung: Ein Image mit einer bekannten Luecke pruefen: Beim ersten Mal kommt eine Mail, beim zweiten keine.
