# check.py: Ebenen, Grenzen, Optionen

## Ebenen

`check.py` leitet die Ebene aus der Lage der Datei ab, nie aus Ordnernamen. Die erste zutreffende Zeile gilt.

| Ebene | Lage | Grenze |
|---|---|---|
| `personal` | `~/.claude/CLAUDE.md` oder `CLAUDE.md` im Ordner aus `CLAUDE_CONFIG_DIR` | 10 KB |
| `area` | Ordner in einem Workspace, der selbst kein Repo ist, etwa ein Bereich mit mehreren Repos | 2 KB |
| `workspace` | Wurzel eines Git-Repos mit mindestens zwei Klonen darunter, oder Ordner ohne Git ueber Klonen | 12 KB |
| `repo` | Wurzel eines Git-Repos oder Worktrees | 8 KB |
| `subfolder` | Ordner unterhalb der Wurzel eines Repos | 4 KB |
| `unknown` | nichts davon | 8 KB |

- `.claude/CLAUDE.md` in einem Projekt zaehlt wie die `CLAUDE.md` daneben.
- Gesucht wird drei Ordner tief. Submodule, Worktrees, Ordner mit Punkt und `node_modules` zaehlen nicht als Klone.
- Ein frisch geklonter Workspace ohne seine Repos sieht aus wie ein `repo`. Setz dann `--level workspace`.

## Optionen

| Option | Wirkung |
|---|---|
| `--level repo` | setzt die Ebene aller genannten Dateien von Hand |
| `--limit repo=6000` | andere Grenze in Bytes fuer eine Ebene, wiederholbar |
| `--limits` | zeigt die Grenzen je Ebene |
| `--max-findings 15` | kuerzt die Liste der Befunde, Standard 40 |

Weicht ein Repo dauerhaft ab, steht der Aufruf mit seinen Optionen in dessen `CLAUDE.md`. Der Hook nutzt immer die
Standardwerte.

## Befunde

| Befund | Stufe | Ausloeser |
|---|---|---|
| `size` | Fehler | Datei groesser als die Grenze der Ebene |
| `prose` | Fehler | Zeile ueber 60 Zeichen ohne Stichpunkt, Tabelle, Ueberschrift oder Zitat |
| `long-line` | Warnung, ab 501 Zeichen Fehler | Zeile ueber 300 Zeichen |
| `date`, `pr-number` | Warnung | Datum, PR- oder Issue-Nummer |
| `why` | Warnung | "weil", "damit", "denn", "deshalb", "daher", "darum" |
| `transition` | Warnung | "noch nicht", "bisher", "vorerst", "ausstehend", "seit dem", "bis auf weiteres" |
| `reason-column` | Warnung | Tabellenspalte "Grund", "Warum", "Begruendung", "Reason", "Why" |

Frontmatter, Codebloecke und HTML-Kommentare zaehlen nur fuer die Groesse, Inline-Code dazu fuer die Zeilenlaenge.
Zeilenenden zaehlen als LF, so ist die Groesse unter Windows dieselbe. Die Woerter sind deutsch: Bei einer englischen
CLAUDE.md findest du Warum und Uebergang nur durch Lesen.

Exit 0: kein Fehler. Exit 1: Fehler offen. Exit 2: falscher Aufruf oder Datei nicht lesbar.
