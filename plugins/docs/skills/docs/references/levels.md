# Mehrere Repos: Workspace und Sub-Bereich

Nur fuer alle, die mehrere Repos buendeln. Bei einem einzelnen Repo brauchst du diese Datei nicht.

Beispiel: Der Workspace `acme/` ist selbst ein Repo. Darin liegt der Sub-Bereich `retail/` mit den Repos `shop` und
`stock`.

```
acme/                     Workspace, die Wurzel (WS-Root)
├── CLAUDE.md
├── .docs/
└── retail/               Sub-Bereich
    ├── .docs/
    ├── shop/.docs/       Repo
    └── stock/.docs/      Repo
```

Jede Ebene hat denselben Ordnersatz und genau eine `.docs/README.md` mit `type: index`.

## Ebene bestimmen

Die erste zutreffende Frage gewinnt.

| # | Frage | Ablage |
|---|---|---|
| 1 | Datensatz? | Datenhaltung des Teams, mit `records: true` in `records/`, siehe [`records.md`](records.md) |
| 2 | Arbeitsweise oder Konfiguration statt Produkt? | `.docs/` der Arbeitsweise, **ausserhalb** des Workspaces |
| 3 | Betrifft mehr als einen Sub-Bereich? | `CLAUDE.md` des WS-Roots, nicht `.docs/` |
| 4 | Betrifft einen Sub-Bereich als Ganzes? | `{sub-bereich}/.docs/`, etwa `retail/.docs/` |
| 5 | Genau ein Repo? | `{sub-bereich}/{repo}/.docs/`, etwa `retail/shop/.docs/` |

Welcher Ordner die eigene Arbeitsweise traegt, steht in deiner `CLAUDE.md`. Gemeint ist der Ort, an dem du Skills und
Einstellungen fuer alle Workspaces pflegst.

**Der Scope entscheidet, nicht der Entstehungsort.** Fuer Vorhaben, also Karten und Changes, heisst das:

| Vorhaben betrifft | Ablage |
|---|---|
| genau ein Repo | dessen `.docs/`, auch wenn die Session am WS-Root begann |
| mehrere Repos oder den Workspace | `.docs/` des WS-Roots |
| mehrere Workspaces oder die Arbeitsweise | `.docs/` der Arbeitsweise |

**Keine Dubletten ueber Ebenen.** Wandert eine Note hoch, wird sie unten geloescht oder verlinkt.

## Vererbung von `lang:` und `records:`

Beide stehen im Frontmatter der `.docs/README.md` und vererben nach unten: WS-Root → Sub-Bereich → Repo.

- **Es gilt die naechstgelegene `.docs/README.md`, die den Schluessel traegt**, von der eigenen Ebene nach oben
  gesucht. Nicht pauschal der Wert des WS-Roots.
- **Traegt ihn keine Ebene**, ist `lang:` `en`, und `records/` bleibt aus.
- **Der Schluessel steht im Repo selbst**, nicht in einer zentralen Liste der Repos. So nimmt ein uebergebenes Repo
  seine Einstellung mit.

| WS-Root | `retail/` | `retail/shop/` | Sprache in `retail/shop/.docs/` |
|---|---|---|---|
| `lang: de` | – | – | `de` |
| `lang: de` | `lang: en` | – | `en` |
| `lang: de` | `lang: en` | `lang: de` | `de` |
| – | – | – | `en` |
