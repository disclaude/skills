---
name: build
version: 1
description: 'Bauen, testen, linten und Typen pruefen mit dem Befehl des Repos, im Devcontainer statt direkt auf dem Rechner, nie geraten. Triggers auf bauen, build, compile, test, lint, typecheck, verify, Pakete installieren, Lockfile, "laeuft das durch", "sind die Tests gruen", "vor dem Push", "Docker laeuft nicht", ./dev.'
---

# build

Dieser Skill sagt, wie du den richtigen Befehl findest, wo du ihn ausfuehrst und was du danach meldest. Die Befehle
selbst stehen im Repo.

## Den Befehl finden

**1. Nimm den Befehl des Repos, rate nie.** Die erste Quelle gewinnt:

| Quelle | Beispiel |
|---|---|
| `CLAUDE.md`, Abschnitt zum Bauen und Testen | „Vor dem Merge: `./dev check`“ |
| der eine Befehl des Repos, ohne Argument aufgerufen | `./dev` listet `build`, `test`, `check` |
| der Workflow der CI | `.github/workflows/build.yml` ruft `./dev check` |
| `.devcontainer/` ohne eigenen Befehl | `devcontainer exec --workspace-folder . sh -c '<befehl>'` |

Findest du nichts, sag es und frag. Ein geratener Befehl, der zufaellig durchlaeuft, ist schlimmer als eine Frage.
Beispiel: In `acme/shop` liegt eine `package.json`. Trotzdem ist `npm run build` geraten, denn die `CLAUDE.md` nennt
`./dev check`.

**2. Fehlt der Befehl in der `CLAUDE.md`, schlag die Zeile dafuer vor.** Dann sucht ihn der Naechste nicht noch einmal.

## Ausfuehren

**3. Fuehr Build, Test, Lint und das Installieren von Paketen im Devcontainer aus, wenn das Repo einen hat.** Skripte
fremder Pakete laufen dabei mit deinen Rechten und saehen sonst Schluessel und Browserprofile des Rechners. Ein nativer
Befehl in der Doku sagt, was laeuft, nicht wo.
Beispiel: `./dev test` statt `go test ./...` auf dem Rechner, auch nicht „nur kurz zum Pruefen“.

**4. Weich nicht auf den Rechner aus, wenn Docker nicht laeuft oder die Einrichtung fehlt.** Melde es und nenn, was
fehlt. Installier keine SDKs und keine Versionsverwaltung.
Beispiel: „Docker laeuft nicht, `docker info` scheitert. Startest du es? Dann lasse ich die Tests laufen.“

**5. Trenn Befehle, die enden, von solchen, die weiterlaufen.** Build und Test startest du selbst. Ob du die Anwendung
starten darfst, sagt die `CLAUDE.md`, sonst frag: Beim User laeuft sie vielleicht schon und belegt Port und Datenbank.
Was weiterlaeuft, startest du im Hintergrund.
Beispiel: `./dev test` endet von selbst, `./dev serve` nicht.

## Danach

**6. Gruen heisst Exit-Code 0, nicht „sah gut aus“.** Lass vor der Uebergabe den Befehl laufen, der vor dem Merge gruen
sein muss, auf dem letzten Stand.

**7. Sieh nach dem Lauf nach geaenderten Dateien.** Ein geaendertes Lockfile gehoert in den Commit, wenn du
Abhaengigkeiten geaendert hast. Sonst melde es: Dann passte es schon vorher nicht.
Beispiel: Nach `./dev build` zeigt `git status` eine geaenderte `go.sum`.

**8. Berichte einen Fehlschlag mit Befehl und Ausgabe.** Umgeh ihn nicht: keinen Test ueberspringen, kein
`--no-verify`, kein „lief lokal aber“.
Beispiel: „`./dev check` ist rot: `TestCancelShipped` erwartet 409, bekam 200.“

## Abgrenzung

| Thema | Skill, falls vorhanden |
|---|---|
| Devcontainer und den einen Befehl einrichten | `hardening` |
| CI, Cache, Ausloeser | `ci` |
| Welche Tests es gibt und wann sie laufen | `software-engineering` |
| Ein Lauf dauert lange oder haengt | `background-supervision` |

Alle Beispiele stammen aus dem erfundenen Projekt `acme/shop`.
