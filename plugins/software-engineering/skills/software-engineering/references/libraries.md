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

**4. Schreib Versionen exakt und lass Updates gesammelt von einem Bot kommen.**
Beispiel: `1.2.3` statt `^1.2`. Einmal je Woche kommt ein Pull Request mit allen Updates.
Ausnahme: Actions in der CI, dort gilt Regel 8 im Skill `ci`, falls vorhanden.
Pruefung: Ein Test oder Linter bricht bei einem Bereich.
