# Fallen

- **Muster schlaegt Regel.** Wer eine CLAUDE.md erweitert, imitiert den Stil, den er dort sieht. Eine Datei voller
  Absaetze erzeugt weitere Absaetze. Erst bereinigen, dann erweitern.
- **"Stand" waechst am schnellsten.** Ein Abschnitt, der festhaelt, was es gibt, wird mit jedem Pull Request laenger. Er
  gehoert von Anfang an in die Spec.
- **Lauf alt ueber einen Sub-Agent.** Er kennt die neue Fassung schon und beantwortet "alt" mit dem Wissen von "neu".
  Nur `ask.py`, nie ein Sub-Agent.
- **Lauf ohne geladene CLAUDE.md.** Er antwortet ohne Regeln und sieht trotzdem gueltig aus. `ask.py` sperrt die
  bekannten Orte, die Kanarie meldet den Rest (Exit 3, `UNGUELTIG:`).
- **Geteilte Datei gegen die persoenliche Ebene gekuerzt.** Wer mit seiner `~/.claude/CLAUDE.md` prueft, sieht eine
  Regel doppelt und streicht sie. Den anderen im Team fehlt sie dann.
- **Unterordner-CLAUDE.md**, etwa `api/CLAUDE.md`, laedt erst, wenn dort gelesen wird, aber dann vollstaendig. Sie folgt
  derselben Regel mit kleinerer Grenze.
- **Worktrees** tragen eine Kopie. Bereinigt wird im Branch der Aufgabe, andere Worktrees ziehen nach, sobald ihr Branch
  `main` aufnimmt. Nicht in fremden Worktrees editieren.
- **`main` laeuft weiter, waehrend die Bereinigung im Branch liegt.** Bis zum Merge schreiben andere in die alte, lange
  Fassung. Zieh `main` direkt vor dem Merge per Merge-Commit nach, behalte die schlanke Fassung und trag jede Aenderung
  der Gegenseite in ihr neues Ziel. Halt den Branch kurz: Eine Bereinigung, die tagelang offen liegt, holt man nie ein.
