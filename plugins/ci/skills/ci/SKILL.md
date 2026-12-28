---
name: ci
version: 1
description: 'Wann ein CI-Lauf startet, was er veroeffentlichen darf und wie er schnell bleibt, mit Beispielen fuer GitHub Actions, Gitea Actions und Bitbucket Pipelines. Vor jeder Arbeit an einer CI-Datei laden. Triggers auf CI, Pipeline, Workflow, .github/workflows, .gitea/workflows, bitbucket-pipelines.yml, Dependabot, Runner, Actions-Minuten, Pfadfilter, concurrency, Cache, "CI ist langsam", "Build laeuft doppelt".'
---

# ci

Regeln fuer die CI, gueltig in jedem System. Was dort anders geht, steht je System in einer eigenen Datei:

| System | Detail |
|---|---|
| GitHub Actions, Dependabot | [`references/github-actions.md`](references/github-actions.md) |
| Gitea Actions | [`references/gitea-actions.md`](references/gitea-actions.md) |
| Bitbucket Pipelines | [`references/bitbucket-pipelines.md`](references/bitbucket-pipelines.md) |

Was ein Release ausmacht, welche Tests laufen und wie nach Geheimnissen gesucht wird, regelt der Skill
`software-engineering`, falls vorhanden. Bei Widerspruch gilt die Regel des Repos.

## Start

**1. Lass jede Aenderung auf dem Default-Branch genau einen automatischen Lauf je Artefakt ausloesen.**
Beispiel: `release.yml` prueft und veroeffentlicht `main`. Dann startet `build.yml` auf `main` nicht.
Pruefung: Nach einem Merge steht je Artefakt ein Lauf in der Liste.

**2. Entscheide am Kontingent, ob Branches und Pull Requests von selbst bauen, und schreib es in die `CLAUDE.md`.**

| Minuten | Branch und Pull Request |
|---|---|
| frei oder reichlich, etwa oeffentliches Repo oder eigener Runner | automatisch, einmal je Stand |
| bezahlt oder knapp | nur von Hand, vor dem Merge aber Pflicht |

Beispiel: „Branches bauen nur von Hand. Vor dem Merge laeuft `shop.yml` einmal gruen auf dem letzten Commit.“
Pruefung: Review. Der Pull Request zeigt einen gruenen Lauf fuer seinen letzten Commit.

**3. Gib dem Lauf auf dem Default-Branch einen Pfadfilter.**

| Artefakte im Repo | Filter | Folge |
|---|---|---|
| eines | Negativliste: was nie in Build oder Pruefung eingeht | Neue Dateien loesen im Zweifel einen Lauf aus. |
| mehrere | je Artefakt ein Workflow mit Positivliste: Ordner, geteilte Eingaben, eigene CI-Datei | Eine neue Eingabe muss in die Liste, sonst bleibt das Artefakt still alt. |

Beispiel: `README.md` steht auf der Negativliste. `.docs/specs/` nicht, denn ein Test liest die Anforderungen von dort.
Pruefung: Review. Jede Datei, die Build oder Pruefbefehl liest, loest einen Lauf aus.

**4. Veroeffentliche nur vom Default-Branch, auch bei einem Start von Hand.** Ein Release ueber einen Tag zeigt auf
einen Commit des Default-Branches.
Beispiel: Ein Start auf `feature/cart` baut das Image und endet dort. Ein Start auf `main` veroeffentlicht, etwa um ein
neues Basis-Image zu uebernehmen.
Ausnahme bei knappen Minuten oder wenn der warme Lauf ueber fuenf Minuten dauert: Der Lauf auf dem Branch darf den Bau
des Release weglassen. Preis: Ein kaputter Bau faellt erst auf dem Default-Branch auf. Veroeffentlicht wird dann nichts,
die Behebung ist ein weiterer Pull Request.
Pruefung: Einen Branch von Hand starten. In der Registry erscheint nichts.

**5. Lass neue Laeufe auf Branches alte ersetzen, Veroeffentlichungen aber anstehen.** Ein Abbruch beim Hochladen
hinterlaesst eine halbe Version.
Beispiel: Nach zwei schnellen Merges wartet der zweite Lauf auf den ersten.
Pruefung: Zweimal kurz nacheinander pushen, einmal auf einem Branch, einmal auf dem Default-Branch.

## Umgebung

**6. Fuehr den Pruefbefehl des Repos in derselben Umgebung aus wie lokal.** Eine Stelle nennt das Image, ein eigenes in
exakter Version, ein fremdes dazu mit Digest. Muss die CI-Datei es wiederholen, vergleicht ein Schritt beide.
Beispiel: Der Lauf liest das Image aus `.devcontainer/devcontainer.json` und ruft darin `./dev check`.
Brauchen nur die teuren Tests einen Browser oder einen C-Compiler, bekommt die CI im selben Dockerfile eine eigene
schlanke Stufe ohne sie. Die Stufe fuer lokal baut auf ihr auf. Dieselbe Umgebung heisst dann: Jedes Werkzeug steht
einmal da, in einer Version. Lokal kommt nur etwas dazu.

```dockerfile
FROM golang:1.27.5-trixie@sha256:… AS ci
# linter and everything ./dev check calls

FROM ci AS full
# browser, only for ./dev check-slow
```

Die Stufe `ci` kommt fertig aus der privaten Registry. Ihr Tag ist der Hash ihrer Eingaben. Gebaut und hochgeladen wird
sie nur, wenn der Tag fehlt.
Pruefung: Eine neue Version des Images steht nach der Aenderung an einer Stelle lokal und in der CI. Mit eigener Stufe
baut ein zweiter Lauf ohne Aenderung am Dockerfile kein Image.

**7. Lade Werkzeuge als fertiges Binary in exakter Version und pruef ihre SHA-256.** Bau sie nicht im Lauf aus dem
Quellcode. Am besten stecken sie schon im Image aus Regel 6.
Beispiel: `./dev` nennt Version und Pruefsumme des Linters, statt ihn mit `go install` zu bauen.
Pruefung: Eine Ziffer der Pruefsumme aendern, der Lauf bricht ab.

**8. Pinne fremde Actions auf den vollen Commit-SHA, die des Anbieters selbst auf den Major.** Das ist die einzige
Ausnahme von der exakten Version in `software-engineering`: Dem Anbieter vertraust du ohnehin. Alles andere, auch von
bekannten Firmen, ist fremd. Oft genuegt statt einer fremden Action ein Befehl.
Beispiel: `actions/checkout@v7`, aber `docker/login-action@<voller SHA> # v4.6.0` oder gleich `docker login`.
Den aktuellen Stand nennt die Seite „Releases“ der Action, nicht das Gedaechtnis.
Pruefung: Eine Suche nach `uses:` findet ausser `actions/` und `github/` nur SHAs mit 40 Zeichen.

## Tempo

**9. Kompiliere nichts doppelt.** Ein eigener Bau vor Tests, die dasselbe kompilieren, entfaellt. Das Binary fuer ein
Image entsteht vor `docker build` mit dem Cache des Laufs, das Dockerfile kopiert es nur.
Beispiel: `docker build` kompilierte ohne Cache und brauchte 3:55 min, mit fertigem Binary 0:17 min.
In Go baust du es mit `-buildvcs=false`. Sonst steckt der Commit im Binary, und auch ein Commit, der nur Text aendert,
ergibt ein anderes. Version und Commit traegt das Image als `ENV`, nach Regel 2 im Kapitel Auslieferung von
`software-engineering`.
Pruefung: Im Protokoll kompiliert ein warmer Lauf nur, was sich geaendert hat.

**10. Bilde den Schluessel des Caches aus allem, was seinen Inhalt ungueltig macht.** Das sind Image, Version der
Werkzeuge und Lock-Datei. Ein Cache fuer Kompiliertes bekommt dazu die Nummer des Laufs und faellt auf den juengsten
passenden zurueck, sonst bleibt er auf dem ersten Stand stehen.
Beispiel: `go-<Image>-<go.sum>-<Lauf>`, ersatzweise `go-<Image>-<go.sum>-`, dann `go-<Image>-`.
Findet das Werkzeug seine Eintraege selbst ueber Hashes, wie Go und der Store von pnpm, kommt als letzter Rueckfall ein
Schluessel ohne Image dazu, hier `go-`. Ein alter Eintrag passt dort oder wird nicht benutzt.
Ausnahme: Go mit cgo. Gos Cache bemerkt geaenderte C-Bibliotheken nicht (`go help cache`), dort steht das Image in jedem
Schluessel. cgo ist an, sobald ein C-Compiler da ist und `CGO_ENABLED=0` fehlt, und `-race` braucht es immer. Ein Cache
mit cgo faengt deshalb auch anders an, etwa mit `cgo-`.
Pruefung: Eine neue Version des Images startet mit Rueckfall warm, mit cgo kalt. Ein zweiter Lauf danach ist immer warm.

**11. Lass nur den Default-Branch den Cache schreiben, Branches lesen ihn.** Sonst verdraengen oder verfaelschen sie
ihn.
Beispiel: Der Schritt zum Speichern hat die Bedingung `main`, der zum Wiederherstellen keine.
Pruefung: Ein Lauf auf einem Branch legt keinen Eintrag an.

**12. Speicher den Cache nach dem letzten Schritt, der kompiliert.** Andere Schalter ergeben andere Eintraege: Ein Test
mit `-race` waermt das statische Binary nicht vor.
Beispiel: Gespeichert vor dem Bau des Binaries, war dieser Schritt in jedem Lauf kalt: 5:54 min statt 0:17 min.
Pruefung: Im zweiten Lauf ist jeder Schritt warm, der kompiliert.

**13. Miss vor jedem Umbau der CI, wo die Zeit bleibt, und danach einen kalten und einen warmen Lauf.** Alle Zeiten
stehen im Pull Request. Vorher heisst: die Zeit je Schritt, Kompilieren gegen Testlauf und die langsamsten Tests.
Beispiel: vorher 24,5 min, dazu die Zeit je Schritt. Danach kalt 16 min, warm 1:45 min.
Derselbe Lauf kann auf einem anderen Runner doppelt so lange dauern. Ein einzelner Lauf belegt also nur einen grossen
Unterschied, fuer einen kleinen brauchst du mehrere.
Pruefung: Review.

**14. Halt den warmen Lauf unter fuenf Minuten, vom Start bis zum hochgeladenen Image, samt Tests.** Der kalte Lauf
steht nur daneben.

| Warmer Lauf | Was es heisst |
|---|---|
| unter 5 min | Ziel erreicht |
| 5 bis 10 min | unguenstig, wird optimiert |
| ueber 10 min | ein Fehler, behoben vor der naechsten Erweiterung der CI |

Tests wegzulassen ist kein Weg dorthin. Teure Tests zu verschieben ist erlaubt, wenn der warme Lauf sonst ueber fuenf
Minuten dauert oder die Minuten knapp sind, und nur nach Regel 6 im Kapitel Tests von `software-engineering`.
Beispiel: Kalt 16 min, warm 1:45 min ist im Ziel. Warm 7 min ist es nicht, auch wenn der kalte Lauf schneller wurde.
Pruefung: Review. Der Pull Request nennt die Zeiten aus Regel 13, sonst zaehlt der letzte Lauf auf dem Default-Branch.

**15. Teil einen Lauf erst nach einer Messung auf mehrere Rechner auf.** Das Warten wird kuerzer, die Minuten werden
mehr: Jeder Job zahlt die Vorbereitung noch einmal, und GitHub rundet ihn in privaten Repos auf volle Minuten auf.
Beispiel: Ein Job braucht 8 min, davon 2 fuer die Vorbereitung. Zwei Jobs brauchen je 5 min: Du wartest 5 statt 8 und
zahlst 10 statt 8.
Bilde die Teile aus der vollstaendigen Testliste, nie von Hand. Sonst laeuft ein neuer Test in keinem.
Beispiel: `go list ./... | awk -v half="$1" 'NR % 2 == half'` gibt jedes zweite Paket, mit `half` 0 oder 1.
Pruefung: Ein Schritt vergleicht alle Teile zusammen mit der Liste.

## Fallen

| Falle | Abhilfe |
|---|---|
| Ein Formatter prueft alle Dateien, der Pfadfilter ueberspringt aber den Doku-Push. Rot wird erst der naechste Code. | Pruefbefehl auch vor reinen Doku-Commits. Die Suche nach Geheimnissen in einem oeffentlichen Repo laeuft ohne Filter. |
| Ein Cache im Container verschwindet mit ihm. | Verzeichnis im Checkout, per Variable gesetzt (`GOMODCACHE`, `npm_config_cache`), in `.gitignore`. |
| Der Cache waechst, bis das Wiederherstellen laenger dauert als der Gewinn. | Groesse ausgeben. 1,4 GB kosteten 60 bis 130 s je Lauf. |
| Ein haengender Lauf verbraucht Stunden. | Zeitlimit je Job, etwas ueber einem kalten Lauf. |
| Eine Matrix aus 19 kurzen Jobs kostet 19 Minuten, wenn je Job aufgerundet wird. | Kurze Pruefungen in einem Job buendeln, Pfadfilter setzen. |
| Tests ohne Zugangsdaten ueberspringen sich selbst, der Lauf ist gruen. | Fehlt ein Geheimnis, bricht der Lauf mit dessen Namen ab. |

## Beispiele in den Dateien

Alle nutzen das erfundene Projekt `acme/shop` in Go mit diesen Befehlen:

| Befehl | Zweck |
|---|---|
| `./dev check` | alles, was vor dem Merge gruen sein muss |
| `./dev check-slow` | nur nach der Ausnahme in Regel 6 im Kapitel Tests: die teuren Tests, etwa Race-Detector und Browser |
| `./dev build` | statisches Binary nach `bin/` |
| `./dev image <version>` | Image aus `bin/`, dazu `shop.tar` und seine Kennung in `image-id` |
| `./dev publish <version>` | laedt `shop.tar`, vergleicht die Kennung, veroeffentlicht nach dem Kapitel Auslieferung |

- Die Schritte zur Suche nach Geheimnissen aus `software-engineering` fehlen in den Beispielen. Sie gehoeren vor
  `./dev check` und zwischen Bau und Hochladen des Images. Der erste braucht einen Checkout mit ganzer Geschichte.
- Die Beispiele gehen von einem fertigen Image in `devcontainer.json` aus. Baut der Devcontainer sein Image selbst, wie
  in den Vorlagen aus `hardening`, dann startet der Lauf ihn mit `devcontainer up` und ruft den Pruefbefehl mit
  `devcontainer exec` auf.
