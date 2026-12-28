# Bitbucket Pipelines

Gilt fuer Bitbucket Cloud. Alles steht in einer Datei, `bitbucket-pipelines.yml`. Hier steht nur, was anders geht als in
[`SKILL.md`](../SKILL.md). Stand der Angaben: Dokumentation vom Dezember 2026.

**1. Leg Builds, die nur von Hand starten, unter `custom:` ab.** `default:` und `branches:` laufen bei jedem Push, auf
den sie passen. `pull-requests:` laeuft zusaetzlich, nicht stattdessen.
Beispiel: `branches: main` laeuft von selbst, `custom: build` startet fuer einen Branch ueber „Run pipeline“. Sind
Minuten reichlich, kommt `pull-requests: '**'` dazu, aber kein `default:`.
Pruefung: Ein Push auf einen Branch mit offenem Pull Request startet hoechstens eine Pipeline.

**2. Filtere auf dem Default-Branch nur nach Pfaden, wenn jeder Push genau ein Commit ist.** Ausserhalb von
`pull-requests:` sieht `condition: changesets` nur den letzten Commit des Pushs. Liegt der Code im vorletzten, wird der
Schritt still uebersprungen und die Pipeline ist gruen.
Beispiel: Ein Push bringt erst eine Aenderung am Code, dann eine an `README.md`. Mit Filter baut nichts. Mit
Squash-Merge ist es ein Commit, und der Filter stimmt.
Pruefung: Review. Neben jedem `changesets` auf dem Default-Branch steht, dass das Repo nur Squash-Merges erlaubt.

- `includePaths` ist die Positivliste, `excludePaths` die Negativliste. Beides zugleich geht nicht.
- Die Bedingung steht am Schritt oder an der `stage`. Die Pipeline startet trotzdem, uebersprungene Schritte kosten
  keine Minuten.
- `**/*.go` trifft keine Dateien im Wurzelordner. Dafuer kommt `*.go` dazu.
- Schreib den Filter an jeden Schritt oder an die `stage`: Nach einem uebersprungenen Schritt laufen die naechsten.

**3. Stell das Veroeffentlichen mit `concurrency-group` an.** Von einer Gruppe laeuft immer nur ein Schritt, die anderen
warten in der Reihenfolge, in der sie dort ankommen. Ein langsamer alter Lauf kann also nach einem neuen ankommen. Den
Zeiger `latest` schuetzt nur der Vergleich der Commits beim Veroeffentlichen.
Beispiel: `concurrency-group: shop-publish` am letzten Schritt.
Pruefung: wie Regel 5 in [`SKILL.md`](../SKILL.md). Einen Weg, alte Laeufe auf Branches von selbst zu ersetzen, nennt
die Doku nicht. Brich sie von Hand ab.

**4. Definier Caches selbst, mit Schluesseldateien.** Die vordefinierten (`maven`, `node`, `pip` …) haben keinen
Schluessel und bleiben bis zu einer Woche auf dem ersten Stand.
Beispiel: Der Schluessel aus `go.sum`, `dev` und `bitbucket-pipelines.yml` wechselt auch mit dem Image.
Pruefung: Eine geaenderte Lock-Datei ergibt im naechsten Lauf einen neuen Cache.

- Ein Cache wird nur gespeichert, wenn die Pipeline gruen ist und es zum Schluessel noch keinen gibt. Fuer Module ist
  das gut. Kompiliertes bleibt auf dem ersten Stand, bis der Schluessel wechselt oder die Woche um ist.
- Die Regeln 10 und 11 aus [`SKILL.md`](../SKILL.md) lassen sich deshalb nur zum Teil umsetzen: Eine Nummer des Laufs
  und einen Ersatzschluessel gibt es nicht, und eine Trennung nach Branches nennt die Doku nicht. Nach einer neuen
  Version des Images ist der Lauf hier also immer kalt.
- Ueber 1 GB, gepackt, wird nichts gespeichert.
- `node` sichert `node_modules`. `npm ci` loescht den Ordner zuerst, der Cache bringt dann nichts. Sicher den Ordner aus
  `npm_config_cache`.
- `docker` sichert keine Schichten von BuildKit, und BuildKit ist der Standard. Ein Binary vor `docker build` zu bauen
  lohnt sich hier besonders.

## Weitere Unterschiede

- **Umgebung:** `image:` gilt fuer alle Schritte. Ein Schritt vergleicht es mit `devcontainer.json`.
- **Docker:** Ein Schritt, der Images baut, braucht `services: [docker]`.
- **Schritte:** Jeder laeuft in einem frischen Container. Weiter reichst du Dateien als `artifacts`, hoechstens 1 GB,
  nach 14 Tagen geloescht. Sie verlieren das Recht zum Ausfuehren.
- **Zeitlimit:** `max-time` in Minuten, je Schritt oder fuer alle. Standard sind 120.
- **Klon:** Es kommen nur die letzten 50 Commits. Fuer die Suche in der ganzen Geschichte: `clone: depth: full`.
- **`[skip ci]`** oder `[ci skip]` in der Commit-Message unterdrueckt die Pipeline.
- **Viele Refs:** Ein Push mit mehr als fuenf Branches oder Tags startet gar nichts.
- **Forks:** Pull Requests aus Forks starten keine Pipeline. Ein Mitglied baut den Stand vor dem Merge selbst.
- **Mehrere Artefakte:** `triggers:` startet mehrere Pipelines aus `custom:` nebeneinander und kennt mit
  `changesetInclude()` eine Positivliste. Ob sie mehr als den letzten Commit sieht, ist ungeprueft.
- **Updates:** Dependabot gibt es hier nicht. Renovate unterstuetzt Bitbucket Cloud. Setz `"minimumReleaseAge": "3
  days"`, Sicherheitsupdates sind davon ausgenommen.

## Beispiel

Ein Artefakt, knappe Minuten, ohne Pfadfilter.

```yaml
image: acme/shop-dev:3.2.0

options:
  max-time: 30

definitions:
  caches:
    go:
      key:
        files:
          - go.sum
          - dev # names the versions of the tools
          - bitbucket-pipelines.yml # names the image
      path: .cache
  steps:
    - step: &check
        name: Check and build
        caches:
          - go
        script:
          - grep -qF '"acme/shop-dev:3.2.0"' .devcontainer/devcontainer.json
          - export GOMODCACHE="$PWD/.cache/mod" GOCACHE="$PWD/.cache/build" GOLANGCI_LINT_CACHE="$PWD/.cache/lint"
          - ./dev check
          - ./dev build
        artifacts:
          - bin/**
    - step: &image
        name: Build the image
        services:
          - docker
        script:
          - chmod +x bin/*
          - ./dev image "1.8.$BITBUCKET_BUILD_NUMBER"
        artifacts:
          - shop.tar
          - image-id

pipelines:
  branches:
    main:
      - step: *check
      - step: *image
      - step:
          name: Publish
          concurrency-group: shop-publish
          clone:
            depth: full # ./dev publish compares commits before it moves latest
          services:
            - docker
          script:
            - export TOKEN="${REGISTRY_TOKEN:?is missing}" NAME="${REGISTRY_USER:?is missing}"
            - echo "$TOKEN" | docker login --username "$NAME" --password-stdin
            - ./dev publish "1.8.$BITBUCKET_BUILD_NUMBER"
  custom:
    build:
      - step: *check
      - step: *image
```

## Quellen

- [Pipeline start conditions](https://support.atlassian.com/bitbucket-cloud/docs/pipeline-start-conditions/)
- [Step options](https://support.atlassian.com/bitbucket-cloud/docs/step-options/)
- [Caches](https://support.atlassian.com/bitbucket-cloud/docs/cache-dependencies/)
- [Artifacts](https://support.atlassian.com/bitbucket-cloud/docs/use-artifacts-in-steps/)
- [Docker commands](https://support.atlassian.com/bitbucket-cloud/docs/run-docker-commands-in-bitbucket-pipelines/)
- [Limitations](https://support.atlassian.com/bitbucket-cloud/docs/limitations-of-bitbucket-pipelines/)
