# GitHub Actions

Was hier anders geht als in [`SKILL.md`](../SKILL.md). Stand der Angaben: Dokumentation vom Dezember 2026.

## Start

**1. Waehl den Ausloeser nach dem Kontingent.** Oeffentliche Repos und eigene Runner kosten nichts. Bei privaten Repos
rundet GitHub jeden Job auf volle Minuten auf.

| Minuten | `on:` |
|---|---|
| frei | `pull_request` und `push` auf `main` |
| knapp | `workflow_dispatch` und `push` auf `main` und `dependabot/**` |

Beispiel: `push` auf alle Branches neben `pull_request` baut jeden Stand doppelt.
Pruefung: Ein Pull Request zeigt je Workflow einen Lauf fuer seinen letzten Commit.

- `workflow_dispatch` erscheint erst als Knopf, wenn die Datei auf dem Default-Branch liegt.
- `pull_request` prueft den Merge mit dem Ziel, `push` und `workflow_dispatch` pruefen den Branch selbst.
- Pfadfilter gelten nicht fuer Tags. `paths` und `paths-ignore` schliessen sich je Ereignis aus.
- Ein per Pfad, Branch oder `[skip ci]` uebersprungener Pflicht-Check bleibt „Pending“ und sperrt den Merge. Setz
  auf einen Pflicht-Check keinen Pfadfilter.
- `[skip ci]` wirkt nur auf `push` und `pull_request`. Hol eine so aufgeschobene Veroeffentlichung von Hand nach.

**2. Setz `cancel-in-progress` ueberall ausser auf `main`.** Von mehreren wartenden Laeufen behaelt GitHub nur den
juengsten. Das genuegt, wenn er alles enthaelt.
Beispiel: siehe `concurrency` unten. Muss jeder Lauf einzeln durch, kommt `queue: max` dazu. Es vertraegt sich nicht
mit `cancel-in-progress: true`.
Pruefung: wie Regel 5 in [`SKILL.md`](../SKILL.md).

## Rechte und Actions

**3. Gib dem Token nur Leserechte und je Job, was er mehr braucht.**
Beispiel: `permissions: contents: read` oben, `packages: write` nur im Job, der nach `ghcr.io` laedt.
Pruefung: Review. Jeder Workflow hat `permissions`.

**4. Nutz statt einzelner SHAs das Lockfile, wenn das Repo es fuer alle Workflows einfuehrt.**
`.github/workflows/actions.lock` haelt den Commit jeder Action fest, auch der indirekten, und Dependabot pflegt es mit.
Es ersetzt dann Regel 8 in [`SKILL.md`](../SKILL.md). Aufgerufene Workflows (`jobs.<id>.uses`) deckt es nicht ab, sie
brauchen weiter einen SHA.
Beispiel: `gh actions-lock` erzeugt die Datei. Von Hand wird sie nie geaendert.
Pruefung: Review. Ein geaendertes `owner_id` oder `repo_id` heisst: Hinter dem Namen steht ein anderes Repo.

## Cache

- Ein Lauf liest Caches seines Branches, des Default-Branches und, bei `pull_request`, des Ziels. Was `main` schreibt,
  koennen also alle lesen.
- Ein Eintrag ist unveraenderlich. Neuer Inhalt braucht einen neuen Schluessel, daher die Nummer des Laufs.
- Eintraege verfallen nach 7 Tagen ohne Zugriff. Ueber 10 GB je Repo fallen die am laengsten ungenutzten weg.
- `actions/setup-*` cachen nur, was sie selbst einrichten. Baut der Lauf im eigenen Container, brauchst du
  `actions/cache` wie im Beispiel.
- Schichten von `docker build` speichert Buildx mit `type=gha` oder in der Registry mit `type=registry`.

## Beispiel

Ein Artefakt, knappe Minuten. Die Datei heisst `.github/workflows/shop.yml`.

```yaml
name: shop

on:
  push:
    branches: [main, 'dependabot/**']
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
  build:
    runs-on: ubuntu-latest
    timeout-minutes: 30
    steps:
      - uses: actions/checkout@v7

      - name: Read the image of the devcontainer
        id: dev
        run: |
          image=$(sed -n 's/.*"image": *"\([^"]*\)".*/\1/p' .devcontainer/devcontainer.json)
          test -n "$image"
          echo "image=$image" >> "$GITHUB_OUTPUT"
          echo "hash=$(echo "$image" | sha256sum | cut -c1-12)" >> "$GITHUB_OUTPUT"

      # "dev" names the versions of the tools. The last key names no image, which is right only without
      # cgo: Go does not notice a changed C library.
      - uses: actions/cache/restore@v6
        with:
          path: .cache
          key: go-${{ steps.dev.outputs.hash }}-${{ hashFiles('go.sum', 'dev') }}-${{ github.run_id }}
          restore-keys: |
            go-${{ steps.dev.outputs.hash }}-${{ hashFiles('go.sum', 'dev') }}-
            go-${{ steps.dev.outputs.hash }}-
            go-

      - name: Check and build
        run: |
          mkdir -p .cache
          docker run --rm --user "$(id -u):$(id -g)" --volume "$PWD:/src" --workdir /src \
            --env CI=true --env HOME=/tmp --env GOMODCACHE=/src/.cache/mod --env GOCACHE=/src/.cache/build \
            --env GOLANGCI_LINT_CACHE=/src/.cache/lint --env CGO_ENABLED=0 \
            "${{ steps.dev.outputs.image }}" sh -c './dev check && ./dev build'

      - if: github.ref == 'refs/heads/main'
        uses: actions/cache/save@v6
        with:
          path: .cache
          key: go-${{ steps.dev.outputs.hash }}-${{ hashFiles('go.sum', 'dev') }}-${{ github.run_id }}

      - name: Build the image
        run: ./dev image "$VERSION"

      - uses: actions/upload-artifact@v7
        with:
          name: image
          path: |
            shop.tar
            image-id
          if-no-files-found: error
          overwrite: true
          retention-days: 3

  publish:
    if: github.ref == 'refs/heads/main'
    needs: build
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

Der Race-Detector laeuft hier nicht mit, er braucht cgo. Er steht in `./dev check-slow`, nach Regel 6 im Kapitel Tests
von `software-engineering`.

Bei freien Minuten prueft `./dev check` mit `-race`. Dann entfallen `CGO_ENABLED=0` und der letzte Schluessel `go-`, und
die Schluessel fangen mit `cgo-` an, siehe Regel 10 in [`SKILL.md`](../SKILL.md). Die Datei beginnt so, der Rest bleibt
gleich:

```yaml
on:
  pull_request:
  push:
    branches: [main]
    paths-ignore: ['.docs/project/**', '.claude/**', README.md, CLAUDE.md]
  workflow_dispatch:
```

### Eigene Stufe fuer die CI

Zu Regel 6 in [`SKILL.md`](../SKILL.md). Der Schritt ersetzt „Read the image of the devcontainer“. Der Job braucht
`packages: write`:

```yaml
      - name: Pull the image of the devcontainer, or build it when its tag is missing
        id: dev
        env:
          TOKEN: ${{ github.token }}
        run: |
          hash=$(git ls-files --stage .devcontainer | sha256sum | cut -c1-12)
          image="ghcr.io/acme/shop-dev:ci-$hash"
          echo "$TOKEN" | docker login ghcr.io --username "$GITHUB_ACTOR" --password-stdin
          if ! docker pull --quiet "$image"; then
            docker build --target ci --tag "$image" .devcontainer
            docker push "$image" || echo "::warning::The image was built, but not stored."
          fi
          echo "image=$image" >> "$GITHUB_OUTPUT"
          echo "hash=$hash" >> "$GITHUB_OUTPUT"
```

- Ein gescheitertes Hochladen warnt nur, denn das Token eines Laufs von Dependabot darf nicht schreiben.
- Liest das Dockerfile Dateien ausserhalb von `.devcontainer/`, gehoeren sie mit in den Hash.
- Je Aenderung am Dockerfile bleibt ein Tag liegen. Raeum alte weg.

### Tests nur, wenn der Stand noch nicht geprueft ist

Zu Regel 1 im Kapitel Auslieferung von `software-engineering`, nur unter der Bedingung dort. Der Job braucht
`actions: read`:

```yaml
      - name: Ask whether a green run already had this tree
        id: guard
        if: github.ref == 'refs/heads/main'
        env:
          GH_TOKEN: ${{ github.token }}
        run: |
          tree=$(git rev-parse 'HEAD^{tree}') || tree=
          passed=$(timeout 60 gh api \
            "repos/$GITHUB_REPOSITORY/actions/workflows/shop.yml/runs?status=success&per_page=100" \
            --jq '.workflow_runs[] | select(.event != "pull_request") | .head_commit.tree_id') || passed=
          if [ -n "$tree" ] && grep -qxF "$tree" <<< "$passed"; then
            echo "tested=true" >> "$GITHUB_OUTPUT"
          fi
```

`./dev check` steht dann in einem eigenen Schritt mit `if: steps.guard.outputs.tested != 'true'`, `./dev build` laeuft
immer.

- Scheitert die Abfrage, bleibt sie leer oder dauert sie laenger als eine Minute, wird getestet.
- Laeufe zu `pull_request` zaehlen nicht: Sie pruefen den Merge, nennen aber den Commit des Branches.
- Ein gruener Lauf auf `main` zaehlt auch, wenn er die Tests uebersprungen hat, denn vor ihm war derselbe Tree gruen.
- Der Workflow gehoert selbst zum Tree. Wer ihn aendert, testet neu.
- Ueberspringt `main` die Tests, waermt er den Cache nur noch fuer den Bau.

### Teure Tests einmal im Monat

Zu Regel 6 im Kapitel Tests von `software-engineering`, nur unter der Bedingung dort. Die Datei heisst
`.github/workflows/shop-slow.yml`:

```yaml
name: shop-slow

on:
  schedule:
    - cron: '37 4 1 * *'
  workflow_dispatch:

permissions:
  contents: read

jobs:
  slow:
    runs-on: ubuntu-latest
    timeout-minutes: 60
    steps:
      - uses: actions/checkout@v7

      # Built in the run: the stage with the browser is needed once a month only.
      - name: Build the full image
        run: docker build --target full --tag shop-dev-full .devcontainer

      - name: Run what the branch run leaves out
        run: |
          docker run --rm --user "$(id -u):$(id -g)" --volume "$PWD:/src" --workdir /src \
            --env CI=true --env HOME=/tmp shop-dev-full ./dev check-slow
```

- `schedule` laeuft nur auf dem Default-Branch. In oeffentlichen Repos schaltet GitHub ihn nach 60 Tagen ohne Aktivitaet
  ab.
- Die Mail zu einem roten Lauf bekommt, wer den Workflow angelegt oder `cron` zuletzt geaendert hat. Sieh nach, dass sie
  jemand liest.

### Mehrere Artefakte

Jedes hat seinen Workflow mit einer Positivliste:

```yaml
on:
  push:
    branches: [main, 'dependabot/**']
    paths: ['backend/**', 'contract/**', .github/workflows/backend.yml]
  workflow_dispatch:
```

## Dependabot

**5. Lass Updates einmal je Woche in einem Pull Request kommen, ueber alle Oekosysteme.** Dazu gehoeren auch die
Actions.
Beispiel: `.github/dependabot.yml`

```yaml
version: 2

multi-ecosystem-groups:
  weekly:
    schedule:
      interval: weekly

updates:
  - package-ecosystem: gomod
    directory: /
    patterns: ['*']
    multi-ecosystem-group: weekly

  - package-ecosystem: docker
    directory: /
    patterns: ['*']
    multi-ecosystem-group: weekly

  - package-ecosystem: github-actions
    directory: /
    patterns: ['*']
    multi-ecosystem-group: weekly
```

Pruefung: Review. Zu jeder Datei mit Abhaengigkeiten gibt es einen Eintrag.

**6. Lass den Pull Request von Dependabot immer von selbst bauen, auch bei knappen Minuten.** Ohne Ergebnis ist er
wertlos. Die Laeufe kosten Minuten wie andere, frei sind nur die Jobs von Dependabot selbst.
Beispiel: Der Branch `dependabot/**` steht oben in `push`. Bei `pull_request` ist er schon dabei.
Pruefung: Der naechste Pull Request von Dependabot zeigt einen Lauf.

**7. Sperr ein Update, das andere Pakete noch nicht mitmachen, mit `ignore`.** Nur zurueckzudrehen genuegt nicht, sonst
kommt es wieder. Pruef vorher, ob die neue Version falsch ist oder nur strenger. Strenger heisst: Code anpassen.
Beispiel: Das neue Major des Testwerkzeugs passt nicht zu dessen Erweiterung. Am Eintrag des Oekosystems steht:

```yaml
ignore:
  - dependency-name: vitest
    update-types: ['version-update:semver-major']
```

Pruefung: Review. Ein Kommentar nennt das Paket, das noch fehlt. Bei `0.x` bricht oft schon ein Minor, dann kommt
`version-update:semver-minor` dazu.

- Ein Lauf, den Dependabot ausloest, hat nur Leserechte und sieht nur die eigenen Geheimnisse fuer Dependabot. Der
  Pruefbefehl muss ohne Geheimnisse auskommen.
- Neue Versionen schlaegt Dependabot erst drei Tage nach Erscheinen vor, Sicherheitsupdates sofort. Aendern laesst sich
  das mit `cooldown`.
- Sicherheitsupdates kommen je Paket als eigener Pull Request. Schalte sie in den Einstellungen des Repos ein.
- Bei einem SHA aktualisiert Dependabot auch die Version im Kommentar derselben Zeile. Warnungen zu Luecken gibt es fuer
  Actions mit SHA nicht, nur fuer solche mit Version.
- Von den Befehlen im Kommentar gibt es `@dependabot rebase`, `recreate` und `ignore …`. Zum Mergen gibt es keinen.

## Quellen

- [Workflow syntax](https://docs.github.com/en/actions/reference/workflows-and-actions/workflow-syntax)
- [Dependency caching](https://docs.github.com/en/actions/reference/workflows-and-actions/dependency-caching)
- [Skipping workflow runs](https://docs.github.com/en/actions/how-tos/manage-workflow-runs/skip-workflow-runs)
- [Secure use](https://docs.github.com/en/actions/reference/security/secure-use)
- [Workflow dependency lockfiles](https://docs.github.com/en/actions/concepts/security/workflow-dependency-lockfiles)
- [Actions runner pricing](https://docs.github.com/en/billing/reference/actions-runner-pricing)
- [Dependabot
  options](https://docs.github.com/en/code-security/reference/supply-chain-security/dependabot-options-reference)
- [Dependabot on
  Actions](https://docs.github.com/en/code-security/reference/supply-chain-security/dependabot-on-actions)
