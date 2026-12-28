# Devcontainer

Die Nummern verweisen auf die Regeln in [`SKILL.md`](../SKILL.md). Alle Schluessel erklaert die
[Referenz zu devcontainer.json](https://containers.dev/implementors/json_reference/).

## Einrichten

1. Vorlage nach `.devcontainer/` kopieren, mit allen Dateien daneben. [`dev`](../templates/dev) kommt in die Wurzel des
   Repos und bleibt ausfuehrbar.
2. Name, Ports und die Befehle in `dev` anpassen. Fuer jedes Image Tag und Digest neu nachsehen (Regel 13).
3. `./dev check` aufrufen.
4. Im Container pruefen: `id -u`, `env`, `ls -a ~`. Auf dem Host: `docker ps` und der Besitzer neuer Dateien.

Die CLI kommt ohne Node auf dem Host aus: Ihr
[Installationsskript](https://github.com/devcontainers/cli#install-script) bringt ein eigenes mit, fuer Linux und macOS.

| Vorlage | Anpassen |
|---|---|
| `go` | Ohne Datenbank `db`, `depends_on` und `TEST_DATABASE_URL` streichen. |
| `java-maven` | Eine Datenbank kommt wie bei `go` ueber Compose dazu. `target/` bleibt im Checkout. |
| `node` | pnpm: Version in `packageManager`, dazu ein zweites Volume fuer den Store. |

Brauchen nur teure Tests einen Browser oder einen C-Compiler, bekommt das Dockerfile zwei Stufen: `ci` ohne sie und
darauf `full`. Der Devcontainer nennt dann `target: full` unter `build`, die CI baut `ci`, siehe Regel 6 im Skill `ci`.

Der Skill enthaelt nur Vorlagen, die sich an lebenden Projekten messen lassen. Fuer eine andere Sprache nimm das
offizielle Image der Sprache und das Dockerfile aus `go` als Muster.

## Benutzer und Volumes

- Ein leeres Volume uebernimmt Inhalt und Besitzer des Verzeichnisses im Image. Leg das Verzeichnis deshalb im
  Dockerfile an, mit dem richtigen Besitzer. Fehlt es, gehoert das Volume root.
- Unter Linux gibt die CLI dem `remoteUser` die UID des Host-Benutzers und passt nur dessen Home-Verzeichnis an. Caches
  gehoeren deshalb ins Home-Verzeichnis, etwa `GOPATH=/home/dev/go` statt `/go`.
- Ein Volume im Checkout, etwa `node_modules`, kann das Image nicht vorbereiten. Hier bleibt `chown` in
  `postCreateCommand`.
- Ein Volume auf `~/.cache/go-build` legt auch ein fehlendes `~/.cache` als root an. Leg beide im Dockerfile an.

## Zugangsdaten und Editoren

Die CLI reicht nichts davon durch. VS Code dagegen kopiert beim Start die `.gitconfig`, leitet einen laufenden
SSH-Agenten weiter und teilt den Credential-Helper, siehe
[Sharing Git credentials](https://code.visualstudio.com/remote/advancedcontainers/sharing-git-credentials).
Pruef im Terminal des Editors `echo $SSH_AUTH_SOCK` und `git config --list --show-origin`. Zeigt es Zugangsdaten, ist
Regel 4 verletzt. Code, dem du nicht traust, oeffnest du dann nicht im Editor, sondern startest ihn ueber den Befehl des
Repos.

Braucht ein einzelner Befehl einen Token, gib ihn nur diesem Aufruf, mit wenigen Rechten und kurzer Laufzeit:

```bash
devcontainer exec --workspace-folder . --remote-env "REGISTRY_TOKEN=$REGISTRY_TOKEN" ./dev publish-check
```

`devcontainer exec` uebernimmt keine Variable des Hosts von selbst. Fehlt sie, laeuft der Befehl still mit seiner
Voreinstellung.

**Push im Container sperren.** Als zweite Linie gegen Versehen eignet sich ein Hook in `.githooks/pre-push`:

```bash
#!/bin/sh
[ "${DEVCONTAINER:-}" = "true" ] || exit 0
echo "Push from the host, the devcontainer has no credentials." >&2
exit 1
```

Diese Variablen schalten ihn nur im Container ein, ohne die Git-Konfiguration des Repos zu aendern:

```jsonc
"containerEnv": {
  "DEVCONTAINER": "true",
  "GIT_CONFIG_COUNT": "1",
  "GIT_CONFIG_KEY_0": "core.hooksPath",
  "GIT_CONFIG_VALUE_0": ".githooks"
}
```

Im Container gelten dann nur noch Hooks aus `.githooks`. `git push --no-verify` umgeht den Hook. Der eigentliche Schutz
sind die fehlenden Zugangsdaten.

## Quellen im Volume statt Mount

Ein gemounteter Checkout ist beidseitig beschreibbar, samt `.git`. Code im Container kann dort einen Hook ablegen, den
der naechste Commit auf dem Host ausfuehrt. Wo das zu viel ist, kopiert
[`seed-volume.sh`](../templates/seed-volume.sh) die Quellen ohne `.git` und `.env` in ein Volume:

```jsonc
"workspaceMount": "source=devcontainer-${localWorkspaceFolderBasename}-source,target=/workspace,type=volume",
"workspaceFolder": "/workspace",
"initializeCommand": [
  ".devcontainer/seed-volume.sh",
  "${localWorkspaceFolder}",
  "devcontainer-${localWorkspaceFolderBasename}-source"
]
```

| | Mount | Volume |
|---|---|---|
| Aenderung auf dem Host | sofort sichtbar | erst nach neuem Kopieren |
| `.git`, `.env` | im Container | nicht im Container |
| Ergebnis des Laufs | liegt im Checkout | muss mit `docker cp` zurueck |
| Tempo unter macOS und Windows | langsamer | schnell |

- **Kopier vor jedem Lauf.** Sonst prueft ein laufender Container den alten Stand und meldet Erfolg. Ruf im Befehl des
  Repos `seed-volume.sh` auch dann auf, wenn der Container schon laeuft.
- Pruef die Ausschluesse. `--exclude=bin` nimmt auch Skripte mit, die im Repo liegen. Der Fehler heisst dann
  „No such file“ und klingt nicht nach der Kopie.
- Das Volume fuer Caches liegt ausserhalb des Quellordners, sonst leert das Kopieren es mit.
- Der Quellordner gehoert der UID vom Host. Unter Linux passt das zu Regel 3. Unter macOS bleibt `dev` bei seiner UID,
  dort laeuft der Container als root. Das ist hier vertretbar, denn er schreibt in keinen Ordner des Hosts.

## Dienste und Netz

| Weg | Wann |
|---|---|
| Compose neben dem Devcontainer | Normalfall: Datenbank, Objektspeicher, Mailserver fuer die Tests |
| `host.docker.internal` | ein Dienst laeuft schon auf dem Host |

- Ein Dienst ohne veroeffentlichten Port ist nur im Netz des Projekts erreichbar. Er darf dort ohne Passwort laufen, so
  steht keines im Repo.
- Unter Linux kennt der Container `host.docker.internal` erst mit
  `"runArgs": ["--add-host=host.docker.internal:host-gateway"]`. Der Dienst muss dafuer auch am Docker-Netz lauschen,
  nicht nur auf `127.0.0.1`.
- `forwardPorts` ist ein Hinweis an den Editor, der dann selbst einen Tunnel oeffnet. Die CLI veroeffentlicht damit
  nichts. Ohne Editor braucht es `-p 127.0.0.1:8080:8080` in `runArgs`.
- Braucht nur der Browser den Port, leg eine zweite Konfiguration an, etwa `.devcontainer/run/devcontainer.json`. Die
  fuer Build und CI bleibt ohne Port und belegt keinen.
- Der Dev-Server muss im Container auf `0.0.0.0` lauschen, sonst erreicht ihn der veroeffentlichte Port nicht.

## Docker im Container

Meist genuegt es, den Befehl vor dem Container auszufuehren: `./dev image` baut das Image auf dem Host. Muss ein
Werkzeug im Container Docker aufrufen, nimm das Feature
[`docker-outside-of-docker`](https://github.com/devcontainers/features/tree/main/src/docker-outside-of-docker):

```jsonc
// Socket: the code generator starts a database through Testcontainers. Equals root on the host.
"features": {
  "ghcr.io/devcontainers/features/docker-outside-of-docker:1": {}
}
```

- Das Feature mountet den Socket selbst. Ein eigener Eintrag in `mounts` ist doppelt.
- Pfade in `docker run -v` meinen den Host, nicht den Container.
- Gestartete Container liegen neben dem Devcontainer. Findet
  [Testcontainers](https://java.testcontainers.org/supported_docker_environment/continuous_integration/dind_patterns/)
  sie nicht, setz `TESTCONTAINERS_HOST_OVERRIDE=host.docker.internal`, unter Linux mit `--add-host` von oben.
- `docker-in-docker` ist kein sicherer Ersatz, denn es braucht einen Container mit `privileged`.
- Ins Laufzeit-Image und in den Betrieb gehoert der Socket nie.

## Debugger

Starte ihn nur fuer den einen Lauf. Eine dauerhafte Einstellung wie `MAVEN_OPTS` oeffnet ihn bei jedem Aufruf, und ein
zweiter gleichzeitiger Lauf scheitert am belegten Port. Wer den Port erreicht, kann Code ausfuehren, also gilt Regel 6.

| Sprache | Im Container |
|---|---|
| Java | `java -agentlib:jdwp=transport=dt_socket,server=y,suspend=n,address=*:5005 -jar target/shop.jar` |
| Go | `dlv debug --headless --listen=:2345 --accept-multiclient ./cmd/shop` |
| Node | `node --inspect=0.0.0.0:9229 dist/server.js` |

`dlv` fehlt im offiziellen Go-Image und gehoert gepinnt ins Dockerfile (Regel 2).

Laeuft die IDE auf dem Host, ordne den Ordner im Container dem Checkout zu. Sonst findet sie die Quellen nicht.

## Fehlersuche

| Zeichen | Ursache | Abhilfe |
|---|---|---|
| `permission denied` im Cache | Das Volume entstand, bevor das Verzeichnis im Image war. | `./dev down`, Volume loeschen, neu starten |
| Aenderung am Dockerfile wirkt nicht | `devcontainer up` nimmt den vorhandenen Container. | `./dev down`, danach neu starten |
| `additional privileges requested` beim Bau ueber Compose | Bake verweigert die Dateien, die die CLI ausserhalb des Projekts anlegt. | `BUILDX_BAKE_ENTITLEMENTS_FS=0`, in [`dev`](../templates/dev) gesetzt |
| `Conflict. The container name … is already in use` | Zwei Checkouts in gleichnamigen Ordnern. | einen Ordner umbenennen |
| `not a git repository` im Container | In einem Worktree zeigt `.git` auf einen Ordner, der nicht gemountet ist. | Git auf dem Host nutzen |
| `error obtaining VCS status` bei `go build` | dieselbe Ursache | `GOFLAGS=-buildvcs=false` in `environment` |
| Endlosschleife beim Aufruf von `./dev` | `DEVCONTAINER=true` fehlt im Container. | in `containerEnv` oder Compose setzen |
| Die IDE findet keine Abhaengigkeit, der Build schon | Der Dienst der IDE laeuft als root und sucht in `/root/.m2`. | `USER` im Dockerfile setzen, nicht nur `remoteUser` |

Das Verhalten der IDE in der letzten Zeile stammt aus einer Beobachtung mit IntelliJ im Mai 2026. Neuere Versionen sind
nicht geprueft.
