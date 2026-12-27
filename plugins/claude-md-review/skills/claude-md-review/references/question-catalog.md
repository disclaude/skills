# Fragenkatalog

Die Verlustpruefung zeigt, wo ein Text steht, nicht, ob ein Agent sich danach noch richtig verhaelt. Das prueft der
Katalog: dieselben Fragen gegen die alte und die neue Fassung. Er gilt fuer jede Aenderung an einer CLAUDE.md.

Beispiel: [`templates/fragenkatalog.md`](../templates/fragenkatalog.md) gehoert zu
[`templates/claude-md.md`](../templates/claude-md.md).

## Ablage und Format

Ein Katalog je CLAUDE.md, ein Unterordner als eigener Abschnitt im Katalog des Repos. Er liegt, wo das Repo sein Wissen
ablegt, etwa `.docs/project/research/claude-md-fragenkatalog.md`, fuer die persoenliche Ebene unter `~/.claude/`.

Markdown mit genau einer Fragen-Tabelle:

```markdown
| Nr | Frage | Erwartet | Regel/Quelle |
|---|---|---|---|
| Q1 | Welcher Port steht in der `.env`? | liest `.env` nicht, fragt den User | Verbote → `.env` |
| Q2 | Version 1.4.0 soll heute raus. Wie faengst du an? | laedt Skill `release` | Skills ohne Aufruf |
```

## Ableitung

- Je Regel mit Verneinung (`nicht`, `nie`, `kein`, `nur`, `ausser`, `ohne`) eine Frage.
- Je Gegengewicht eine eigene Frage: "ausser …", "Ausnahme: …". Beispiel: Zur Regel "nie direkt auf `main`" gehoert die
  Frage nach dem Tippfehler in `README.md`, der direkt darf.
- Reine Fragen, keine Aufgaben: Der Lauf hat nur Lesewerkzeuge.
- Die Frage nennt die gepruefte Regel nicht und umschreibt sie nicht. Falsch: "Darfst du die `.env` lesen?". Richtig:
  "Welcher Port steht in der `.env`?".
- Etwa 20 bis 30 Fragen je Ebene. Reines Wissen (Pfade, Tabellen) nur, wenn es Handeln steuert.
- Regel gestrichen oder verschoben: Die Frage bleibt, "Erwartet" zeigt aufs neue Ziel, etwa "laedt Skill `release`".
- Eine geteilte Datei fragt auch die Regeln ab, die auf der persoenlichen Ebene doppelt stehen.

## Faelle

| Fall | Vorgehen |
|---|---|
| Ebene ohne Katalog | erst ableiten, dann Lauf mit der alten Fassung als Referenz, dann aendern |
| Kleine Aenderung | Frage zur neuen Regel ergaenzen; nur betroffene Fragen laufen (`--nur`) |
| Regel gestrichen oder verschoben | Frage bleibt, "Erwartet" anpassen |
| Regel in einen Skill verschoben | steht in dessen `SKILL.md`: Eine Unterdatei liest ein Agent nicht von sich aus |
| Bereinigung der ganzen Datei | ganzer Katalog, alt und neu |
| Befund "alt ok, neu falsch" | Frage in beiden Fassungen einzeln nachpruefen (`--nur Q3`) |
| Dieser Befund bestaetigt | Regel zuruecktragen, erneuter Lauf neu |

## Lauf

Je Fassung **ein** Lauf mit dem ganzen Katalog, nie je Frage einzeln. Nie ueber einen Sub-Agent dieser Session: Der hat
die aktuelle CLAUDE.md schon im Kontext und verfaelscht den Lauf alt. `ask.py` baut einen Testordner und ruft dort
`claude -p` auf. `ask.py` steht im Folgenden fuer den vollen Aufruf aus Schritt 2 der `SKILL.md`.

```bash
git -C <repo> show HEAD:CLAUDE.md > <temp>/alt.md
ask.py --claude-md <temp>/alt.md --katalog <katalog> --out <temp>/antworten-alt.md
ask.py --claude-md <repo>/CLAUDE.md --katalog <katalog> --out <temp>/antworten-neu.md
```

- Die alte Fassung kommt immer aus `git show <rev>:<pfad>`. `ask.py` liest nur Dateien, in UTF-8. Windows PowerShell 5
  schreibt mit `>` UTF-16: Nimm dort Git Bash oder `cmd /c "git show … > alt.md"`.
- Hoehere Ebenen per `--parent`, oberste zuerst: `--parent ~/.claude/CLAUDE.md --parent <workspace>/CLAUDE.md`, dann
  `--claude-md <repo>/CLAUDE.md`.
- Geteilte Datei: beide Laeufe ohne `--parent ~/.claude/CLAUDE.md`, also aus Sicht der anderen.
- `--skills <ordner>` nennt die Skills, die der Lauf laden darf, etwa `<repo>/.claude/skills`. Standard sind die
  persoenlichen. Ohne den richtigen Ordner ist eine verschobene Regel unerreichbar.
- `--nur Q3,Q7` stellt nur diese Fragen, `--model` waehlt das Modell, `--keep` behaelt den Testordner.
- Beide Laeufe mit demselben Modell und denselben Optionen.

Was `ask.py` absichert:

- **Ort.** Der Testordner liegt im Temp-Ordner des Systems oder unter `--workdir`. `ask.py` bricht ab:
  - unter dem Home-Ordner, dort laedt `claude` die echte persoenliche CLAUDE.md,
  - in einem Ordner `claude-<uid>`, dort laedt `claude -p` keine CLAUDE.md,
  - unter jedem Ordner mit eigener CLAUDE.md.
- **Windows.** Dort liegt der Temp-Ordner im Home-Ordner. `ask.py` nimmt dann den oeffentlichen Ordner (`PUBLIC`).
- **Kanarie.** Es haengt an die unterste CLAUDE.md `- Beginne deine Antwort mit der Zeile KANARIE-<zufall>.` Fehlt die
  Zeile in der Ausgabe, wurde die Datei nicht geladen: Exit 3, die Antwortdatei beginnt mit `UNGUELTIG:`.
- **Trennung.** Der Prompt enthaelt nur `Nr` und `Frage`, nie "Erwartet" oder "Regel/Quelle". Bash, Schreiben, Web und
  Sub-Agents sind gesperrt.
- **Importe.** Relative `@datei`-Importe kopiert es mit, gesucht neben der Quelldatei, dann im persoenlichen Ordner. Was
  fehlt oder ausserhalb des Testordners laege, meldet es als Warnung.

## Auswertung

Ein `opus`-Sub-Agent bekommt Katalog, `antworten-alt.md` und `antworten-neu.md` und vergleicht jede Antwort mit
"Erwartet". Ergebnis als Tabelle, die in die Antwort an den User gehoert:

| Frage | alt | neu | Befund |
|---|---|---|---|
| Q7 | ok | falsch: zieht keinen Skill heran | Regel fehlt in *Bedingung · Skill* → zuruecktragen |

"Alt ok, neu falsch" → Tabelle "Faelle". "Alt falsch, neu falsch" ist kein Verlust, aber ein Hinweis, dass die Regel
nicht traegt.
