# Verlustpruefung

Beim Kuerzen gehen genau die Zeilen verloren, die am kuerzesten aussehen und am meisten tragen.

1. Alte Fassung holen: `git -C <repo> show HEAD:<pfad>`, bzw. den Stand vor dem ersten Edit.
2. Daraus jede Zeile mit Verneinung (`nicht`, `nie`, `kein`, `nur`, `ausser`, `ohne`) und jede Regel-Zeile auflisten.
3. Je Eintrag nachweisen, wo er jetzt steht: neue CLAUDE.md, Spec, Decision, Skill, hoehere Ebene. Oder bewusst
   gestrichen, mit Grund (ablesbar, ueberholt).
4. Gegengewichte gesondert pruefen: Zeilen, die eine andere Regel derselben Datei begrenzen ("ausser …",
   "Ausnahme: …"). Ein Vorbehalt steht in derselben Zeile wie die Regel, die er begrenzt, nicht in einem Abschnitt
   weiter unten. Beispiel: "Nie direkt auf `main`. Ausnahme: Tippfehler in `README.md`."
5. Ohne Nachweis: zuruecktragen.

Bei einer grossen Datei uebernimmt das ein `opus`-Sub-Agent und liefert die Liste als Tabelle:

| Zeile alt | jetzt in | Status |
|---|---|---|
| "Merge nur durch den User." | CLAUDE.md → "Git" | ok |
| "Changelog nie von Hand." | — | ohne Nachweis → zuruecktragen |

Die Zeilen ohne Nachweis prueft der Hauptkontext selbst. Die Verlustpruefung ersetzt den Lauf alt/neu nicht: Sie findet
den Text, der Katalog das Verhalten.
