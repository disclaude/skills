# Gitea Actions

Gitea liest dieselbe Sprache wie GitHub. Hier steht nur, was anders ist als in
[`github-actions.md`](github-actions.md). Vieles haengt an der Version von Gitea **und** an der des Runners. Beide
zaehlen getrennt, Gitea springt von 1.27 auf 28. Stand der Angaben: Dezember 2026.

**1. Sieh vor der ersten Zeile nach, welche Versionen laufen.** Ein nicht unterstuetzter Schluessel bricht nichts ab, er
wird still uebergangen.
Beispiel: Auf Gitea 1.25 steht `concurrency` in der Datei und tut nichts.
Pruefung: Review. Die `CLAUDE.md` nennt beide Versionen, und jeder Schluessel aus der Tabelle passt dazu.

| Schluessel | Ab | Davor |
|---|---|---|
| `workflow_dispatch` | Gitea 1.23 | kein Start von Hand |
| `concurrency` | Gitea 1.26.1 | bis 1.25 uebergangen, siehe Regel 2; 1.26.0 bricht Laeufe fremder Branches ab |
| `permissions` | Gitea 1.26 | uebergangen |
| `timeout-minutes` am Job | Gitea 1.27 mit Runner 2.0 | uebergangen, es gilt nur die Grenze des Servers, im Standard 3 Stunden |
| `continue-on-error` am Job | Gitea 1.27 mit Runner 2.0 | uebergangen |
| `actions/upload-artifact` ab v4.4 | Runner 3.0 | scheitert |
| Cache je Branch getrennt | Runner 5.3 | jeder Branch liest und schreibt denselben Bestand |
| `environment` am Job | nie | – |

Fuer `queue` in `concurrency` und fuer das Lockfile der Actions nennt die Doku von Gitea keine Unterstuetzung.

**2. Verlass dich vor 1.26 nicht auf eine Warteschlange.** Gitea 1.21 bis 1.25 bricht bei einem neuen Push den laufenden
Lauf desselben Workflows auf demselben Branch von selbst ab, auch auf `main`. Ab 1.26 bricht nur noch `concurrency` ab.
Beispiel: Zwei schnelle Merges brechen auf 1.25 das Hochladen der ersten Version ab. Das Release haengt dort besser an
einem Tag.
Pruefung: wie Regel 5 in [`SKILL.md`](../SKILL.md). Nach einem Update von Gitea noch einmal.

**3. Lass nur vertraute Repos und Branches auf den Runner.** Er gehoert dir, seine Minuten sind frei, aber er behaelt
Netz, Platte und oft den Zugang zu Docker. Branches bauen deshalb meist automatisch, fremde Forks erst nach Freigabe.
Beispiel: Ein Runner mit dem Label `host` fuehrt Jobs ohne Container auf der Maschine aus. Er bedient nur ein Repo.
Pruefung: Review. Zu jedem Runner steht fest, welche Repos er bedient.

**4. Lass den Pruefbefehl per `container:` im Image laufen, nicht per `docker run -v`.** Der Job steckt oft selbst in
einem Container und spricht mit dem Docker des Rechners. Dort gibt es den Pfad des Checkouts nicht, der Ordner ist leer.
Erst der Docker-Proxy des Runners uebersetzt ihn, im Container zuverlaessig ab Runner 3.5.
Beispiel: `container: acme/shop-dev:3.2.0`. Ein Schritt vergleicht den Namen mit `devcontainer.json`.
Pruefung: Der Vergleich wird rot, wenn nur eine der beiden Stellen geaendert ist.

## Weitere Unterschiede

- **Ordner:** Gitea nimmt den ersten vorhandenen: `.gitea/workflows`, sonst `.github/workflows`. Mit einem eigenen
  Ordner laufen die Dateien fuer GitHub hier nicht.
- **Kontext:** `gitea.…` und `github.…` gelten beide. Nimm `github.…`, dann bleibt die Datei uebertragbar.
- **Woher Actions kommen:** `actions/checkout@v7` laedt von GitHub, ausser der Betreiber stellt auf die eigene Instanz
  um. Eine volle URL geht immer: `uses: https://github.com/actions/checkout@v7`.
- **Actions pinnen:** Es gilt Regel 8 in [`SKILL.md`](../SKILL.md), `actions/` zaehlt auch hier als Anbieter. Der Runner
  holt verschobene Tags bei jedem Job neu.
- **Cache:** Er liegt beim Runner, nicht bei Gitea. Mehrere Runner teilen ihn nur mit gemeinsamem Cache-Server oder
  S3-Speicher, sonst ist ein Lauf mal kalt, mal warm. Standard: 7 Tage ohne Zugriff, 10 GB je Repo.
- **Cache vor Runner 5.3:** Die Bedingung `main` am Speichern schuetzt nur, wenn niemand die Datei auf einem Branch
  aendert. Fuer Release-Binaries dort ohne Cache bauen.
- **Pflicht-Checks:** Ueberspringt ein Pfad- oder Branch-Filter den Workflow, zaehlt der Check ab 1.27 als bestanden,
  bei GitHub sperrt er. Ausnahme: Pull Requests aus Forks.
- **`[skip ci]`** wirkt auch im Titel des Pull Requests. Der Betreiber kann die Liste der Woerter aendern.
- **Registry von Gitea:** Zum Hochladen von Paketen und Images verlangt die Doku ein eigenes Zugriffstoken statt
  `GITEA_TOKEN`.
- **Ausdruecke:** Bis 1.27 sichert die Doku fuer Bedingungen nur `always()` zu. Probier `failure()` und `cancelled()`
  auf der eigenen Version aus.
- **Meldungen:** `::error::` steht nur im Protokoll, nicht am Pull Request.
- **Updates:** Dependabot gibt es hier nicht. Renovate unterstuetzt Gitea. Setz `"minimumReleaseAge": "3 days"`,
  Sicherheitsupdates sind davon ausgenommen.

## Beispiel

Ein Artefakt, eigener Runner, daher automatisch auf Pull Requests. Braucht Gitea ab 1.27 und Runner ab 5.3. Die Datei
heisst `.gitea/workflows/shop.yml`.

```yaml
name: shop

on:
  pull_request:
  push:
    branches: [main]
    paths-ignore: ['.docs/project/**', '.claude/**', README.md, CLAUDE.md]
  workflow_dispatch:

concurrency:
  group: ${{ github.workflow }}-${{ github.ref }}
  cancel-in-progress: ${{ github.ref != 'refs/heads/main' }}

permissions:
  contents: read

env:
  VERSION: 1.8.${{ github.run_number }}

jobs:
  check:
    runs-on: ubuntu-latest
    container: acme/shop-dev:3.2.0
    timeout-minutes: 30
    steps:
      - uses: actions/checkout@v7

      - name: Compare the image with the devcontainer
        run: grep -qF '"acme/shop-dev:3.2.0"' .devcontainer/devcontainer.json

      # "dev" names the versions of the tools. The image stays in every key: ./dev check runs the race
      # detector here, so with cgo, and Go does not notice a changed C library.
      - uses: actions/cache/restore@v6
        with:
          path: .cache
          key: cgo-3.2.0-${{ hashFiles('go.sum', 'dev') }}-${{ github.run_id }}
          restore-keys: |
            cgo-3.2.0-${{ hashFiles('go.sum', 'dev') }}-
            cgo-3.2.0-

      - name: Check and build
        run: |
          export GOMODCACHE="$PWD/.cache/mod" GOCACHE="$PWD/.cache/build" GOLANGCI_LINT_CACHE="$PWD/.cache/lint"
          ./dev check
          ./dev build

      - if: github.ref == 'refs/heads/main'
        uses: actions/cache/save@v6
        with:
          path: .cache
          key: cgo-3.2.0-${{ hashFiles('go.sum', 'dev') }}-${{ github.run_id }}

      - uses: actions/upload-artifact@v7
        with:
          name: bin
          path: bin/
          if-no-files-found: error
          overwrite: true

  image:
    needs: check
    runs-on: ubuntu-latest
    timeout-minutes: 10
    steps:
      - uses: actions/checkout@v7

      - uses: actions/download-artifact@v8
        with:
          name: bin
          path: bin

      # An artifact does not keep the executable bit.
      - name: Build the image
        run: |
          chmod +x bin/*
          ./dev image "$VERSION"

      - uses: actions/upload-artifact@v7
        with:
          name: image
          path: |
            shop.tar
            image-id
          if-no-files-found: error
          overwrite: true

  publish:
    if: github.ref == 'refs/heads/main'
    needs: image
    runs-on: ubuntu-latest
    timeout-minutes: 10
    steps:
      - uses: actions/checkout@v7
        with:
          fetch-depth: 0 # ./dev publish compares commits before it moves latest

      - uses: actions/download-artifact@v8
        with:
          name: image

      - name: Publish
        env:
          REGISTRY_USER: ${{ secrets.REGISTRY_USER }}
          REGISTRY_TOKEN: ${{ secrets.REGISTRY_TOKEN }}
        run: |
          : "${REGISTRY_USER:?secret is missing}" "${REGISTRY_TOKEN:?secret is missing}"
          echo "$REGISTRY_TOKEN" | docker login --username "$REGISTRY_USER" --password-stdin
          ./dev publish "$VERSION"
```

## Quellen

- [Compared to GitHub Actions](https://docs.gitea.com/usage/actions/comparison), oben die eigene Version waehlen
- [Frequently Asked Questions](https://docs.gitea.com/usage/actions/faq)
- [Runner: Caching](https://docs.gitea.com/runner/cache/) und
  [Runner: Jobs](https://docs.gitea.com/runner/jobs/)
- [Releases des Runners](https://gitea.com/gitea/runner/releases)
- [Gitea 1.26.0](https://blog.gitea.com/release-of-1.26.0/), [1.26.1](https://blog.gitea.com/release-of-1.26.1/) und
  [1.27.0](https://blog.gitea.com/release-of-1.27.0/)
- [Actions-Einstellungen des Servers](https://docs.gitea.com/administration/config-cheat-sheet/)
