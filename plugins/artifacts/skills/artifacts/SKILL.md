---
name: artifacts
version: 1
description: 'Ergebnis fuer andere Leute veroeffentlichen: auf dem eigenen Server (artifact-cli), als Artefakt von Claude oder als Datei. Laden, sobald ein Bericht, eine HTML-Seite, ein Klickdummy oder ein Architekturbild entsteht, auch wenn niemand „veroeffentlichen“ sagt, und vor jedem Artifact-Werkzeug. Triggers auf Artefakt, publish, Bericht teilen, Link zum Weitergeben, Screenshot hochladen, Paste, Aufbewahrungsdauer, "Neue Artefakte auf claude.ai sind hier gesperrt".'
---

# artifacts

## Die Regel

- **Veroeffentliche ein fertiges Arbeitsergebnis mit Publikum ungefragt.** Beispiele: Bericht, Architekturbild,
  Klickdummy, Abnahmeseite. Kein Publikum haben Zwischenstaende, kurze Antworten und Dateien, die ins Repo gehoeren.
- **Zuerst privat.** Oeffentlich nur, wenn der User es ausdruecklich sagt.
- **Der Link steht in der Antwort**, in eigener Zeile. Nenn die Sichtbarkeit dazu. Bei einer Datei steht dort der
  vollstaendige Pfad.
- **Nachbessern heisst dieselbe Seite ersetzen.** Leg keine zweite an, sonst zeigt der verschickte Link auf die alte.
- **Leg eine Kopie im Repo ab**, wie der Skill `docs` es beschreibt. Ohne diesen Skill entfaellt die Kopie.

Veroeffentliche nie, auch nicht privat:

- Geheimnisse: Passwoerter, Schluessel, Tokens, Zugangsdaten,
- Personendaten ohne Anlass,
- Seiten, die eine fremde Person oder Firma vortaeuschen.

## Das Ziel

Lies vor dem ersten Veroeffentlichen der Session beide Variablen:

```bash
printenv ARTIFACTS_TARGET
printenv ARTIFACT_CLI_BASE_URL
```

In PowerShell heissen sie `$env:ARTIFACTS_TARGET` und `$env:ARTIFACT_CLI_BASE_URL`. Keine Ausgabe
heisst nicht gesetzt, ein leerer Wert auch. Die erste passende Zeile gilt:

| `ARTIFACTS_TARGET` | `ARTIFACT_CLI_BASE_URL` | Ziel |
|---|---|---|
| `file` | egal | Datei |
| `claude` | egal | Claude |
| `server` | gesetzt | eigener Server |
| `server` | leer | Datei, und melde die fehlende Adresse |
| anderer Wert, auch `Server` | egal | Datei, und melde den unbekannten Wert |
| leer | gesetzt | eigener Server |
| leer | leer | Claude, falls vorhanden, sonst Datei |

### Eigener Server

Bedienung: [references/server.md](references/server.md). Lies sie vor dem ersten Aufruf.

- **Ruf `artifact-cli` nie ohne gesetzte `ARTIFACT_CLI_BASE_URL` auf.** Es hat eine eingebaute Adresse. Ohne die
  Variable landet die Seite auf einem fremden Server. Setz auch keine geratene Adresse ein.
- Fehlt `artifact-cli`, installier es so, wie die CLAUDE.md oder der Betreiber des Servers es beschreibt. Such keinen
  anderen Weg.
- Fehlt es weiterhin oder ist der Server nicht erreichbar: leg eine Datei ab und melde den Fehler im Wortlaut.
  **Weich nie auf claude.ai aus.**

### Claude

Nimm das eingebaute Werkzeug `Artifact` oder den MCP-Server fuer Claudes Artefakte, nach deren eigenen Regeln. Zum
Nachbessern gib die `url` bzw. den `slug` der Seite mit. Fehlt beides in der Session, leg eine Datei ab. Bei
`ARTIFACTS_TARGET=claude` melde, dass das Ziel fehlt.

### Datei

Nimm den Ort, den der User oder das Projekt nennt, sonst einen sprechenden Namen im Arbeitsordner. Committe die Datei
nicht ungefragt.

## Einrichten

Die Variablen stehen im `env`-Block einer `settings.json`:

```json
{
  "env": {
    "ARTIFACT_CLI_BASE_URL": "https://artifacts.example.com"
  }
}
```

- `~/.claude/settings.json` ist dein Standard, `.claude/settings.json` im Repo gewinnt.
- **Trag es in jedes Repo ein, das abweicht.** Ein Repo innerhalb eines Workspace-Repos erbt dessen Einstellung nicht.
- **Firma ohne eigenen Server: `"ARTIFACTS_TARGET": "file"` ins Repo.** Sonst gilt dort dein persoenlicher Server oder
  claude.ai.
- Zugangsdaten stehen nie in dieser Datei, auch nicht als Teil der Adresse.
- Eine Aenderung gilt ab der naechsten Session.
- Kleine Modelle laden diesen Skill nicht immer von selbst. Dagegen hilft eine Zeile in der CLAUDE.md: „Bericht,
  HTML-Seite oder anderes Ergebnis fuer andere Leute: lade zuerst den Skill `artifacts`.“

## Der Hook

Das Plugin bringt einen Hook mit. Ist das Ziel der eigene Server oder eine Datei, sperrt er neue Artefakte auf
claude.ai. Bestehende darfst du weiter lesen und aktualisieren. Sperrt er, nimm das genannte Ziel und such keinen Umweg.

Er ist ein Netz, kein Ersatz fuer die Regel. Er laeuft nur in Claude Code ab 2.1.287 und nicht, wenn Hooks abgeschaltet
sind. Faellt er aus, geht der Aufruf durch. Dann traegt allein dieser Skill die Regel. Andere Wege nach claude.ai, etwa
Claude Docs, erkennt er nicht. Fuer sie gilt das Ziel genauso.
