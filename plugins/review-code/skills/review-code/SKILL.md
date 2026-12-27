---
name: review-code
version: 3
description: 'Jede Code-Aenderung vor dem Merge pruefen: Korrektheit mit dem eingebauten `code-review`, dann die Regeln des Repos aus `.claude/review/code*.md`, des Kerns und der Sprache, jeden Befund am Code. Triggers auf Code-Review, PR pruefen, "vor dem Merge pruefen", Review-Punkte, Regeldatei, .claude/review/, Befund, Audit eines Stands von main.'
---

# review-code

Ein Pull Request mit Code wird vor dem Merge an zwei Massstaeben geprueft:

| Massstab | Frage | Womit |
|---|---|---|
| **Korrektheit** | Macht der Code, was er soll, ohne Fehler? | eingebauter Skill `code-review` |
| **Regeln** | Haelt er die Regeln des Repos, der Sprache und des gemeinsamen Kerns ein? | dieser Skill |

Der gemeinsame Kern ist der Skill `software-engineering`. Projektfakten stehen nie hier, sondern nur in den
Regeldateien unter `{repo}/.claude/review/`. Jedes Repo pflegt sie selbst.

Alle Beispiele stammen aus dem erfundenen Repo `acme/shop` und zeigen nur die Form: Go-API unter `api/`, React-Web
unter `web/`, Swift-App unter `app/`.

## Wann

- **Vor jedem Merge eines PRs mit Code-Aenderung**, gleich welche Schicht: Core, Web-Logik, Swift-Modelle, Library,
  Werkzeug, Hooks, Skripte.
- **Auch wenn eine Aufgabe ohne Rueckfrage gemerged werden darf.** Geprueft wird trotzdem vorher.
- **Auf Anfrage fuer einen Stand von `main`** (Audit), etwa nach einem Merge ohne Review. Basis ist dann der Commit,
  ab dem geprueft werden soll.

Eine **sichtbare Aenderung** (Web, SwiftUI, jede andere Oberflaeche) durchlaeuft zusaetzlich den Skill `review-ui`.
Er prueft das Bild, nicht den Code. Der Code einer UI-Aenderung wird hier geprueft.

Nicht dafuer: Formatierung und Lint. Das erledigen der Befehl des Repos (steht in dessen `CLAUDE.md`) und die CI. Ein
Review, das Einrueckungen meldet, verdeckt die Befunde, die zaehlen.

## Ablauf

### 1. Diff und geaenderte Dateien bestimmen

```bash
git -C {repo} fetch origin
git -C {repo} diff --name-only origin/{base}...HEAD
git -C {repo} diff origin/{base}...HEAD
```

`{base}` ist der Ziel-Branch des PRs, meist `main`. Fuer ein Audit von `main` ist es der Commit, ab dem geprueft wird.
Er steht dann ohne `origin/` im Befehl. Die Liste der geaenderten Dateien ist die Eingabe fuer Schritt 2.

### 2. Regeldateien waehlen

Waehl nach [Auswahl](#auswahl-der-regeldateien). Die Liste der gewaehlten Dateien gehoert ins Ergebnis, auch wenn sie
leer ist. Wer das Ergebnis liest, muss sehen, an welchen Regeln geprueft wurde und an welchen nicht.

### 3. Korrektheit

Steht der eingebaute Skill `code-review` in der Skill-Liste der Session, ruf ihn per Skill-Tool auf: Level `high`,
Ziel der Diff des PRs (PR-Nummer oder Branch). Er sucht Korrektheitsfehler und prueft nebenbei die Regeln der
`CLAUDE.md`-Hierarchie.

- **Gib ihm nie `--comment` oder `--fix` mit.** Ob etwas gepostet oder behoben wird, regelt Schritt 6.
- **Warte auf sein Ergebnis, bevor Schritt 5 beginnt.** Er kann im Hintergrund laufen und spaeter als Benachrichtigung
  antworten. Schritt 4 darf in dieser Zeit laufen. Wer vorher weitermacht, prueft nur die halbe Liste.

**Ersatz**, wenn der Aufruf nicht verfuegbar ist, etwa in einem Sub-Agenten ohne Skill-Tool: Ein frischer
`opus`-Sub-Agent bekommt den Diff aus Schritt 1 und diesen Auftrag:

> Korrektheitsfehler im Diff finden: Logikfehler, falsche Randfaelle, Datenverlust, Nebenlaeufigkeit, fehlende
> Fehlerbehandlung an Vertrauensgrenzen. Je Befund Datei:Zeile, Beleg, Schwere.

Er bekommt nicht die Zusammenfassung oder Schlussfolgerung der umsetzenden Session. Sonst prueft er deren Sicht statt
des Codes. Im Ergebnis steht, dass der Ersatz lief.

### 4. Regeln

Ein frischer `opus`-Sub-Agent prueft den Diff gegen die Regeln. Er bekommt:

- den Diff aus Schritt 1,
- die gewaehlten Regeldateien als Pfade,
- die Skills, auf die die Regeldateien verweisen, als Pfade (Beispiel: „folgt Skill `golang`“),
- die passenden Dateien aus Kern und Sprache als Pfade, siehe [Kern und Sprache](#kern-und-sprache).

Er bekommt **nicht** die Schlussfolgerung oder Zusammenfassung der umsetzenden Session. Er liefert je Befund:

| Feld | Inhalt |
|---|---|
| Ort | `Datei:Zeile` |
| Regel | woertlich aus der Datei, mit Dateiname |
| Beleg | was im Diff gegen die Regel steht |
| Schwere | `muss` (vor dem Merge beheben), `soll` (beheben oder begruendet stehen lassen), `Hinweis` |

Eine Regel, die der Diff gar nicht beruehrt, ist kein Befund. Laeuft die Session ohne Sub-Agenten, prueft der
Hauptkontext selbst und nennt das im Ergebnis.

Was entfaellt, haengt davon ab, was da ist:

| Regeldatei gewaehlt | `software-engineering` in der Session | Schritt 4 |
|---|---|---|
| ja | ja | prueft Regeldateien, Kern und Sprache |
| ja | nein | prueft die Regeldateien, die Skills, auf die sie verweisen, und den Skill der Sprache, falls da |
| nein | ja | prueft Kern und Sprache |
| nein | nein | entfaellt |

Hat das Repo keine Regeldatei, nennt das Ergebnis „keine Regeln unter `.claude/review/`“. Die Schritte 3 und 5 laufen
immer.

#### Kern und Sprache

**So kommt der Sub-Agent an die Dateien.** Plugins liegen nicht im Repo, und der Sub-Agent kennt ihren Ort nicht.

1. Der Hauptkontext laedt `software-engineering` per Skill-Tool, dazu den Skill jeder Sprache und jedes Frameworks im
   Diff. Er laedt nur, was in der Skill-Liste der Session steht. Ohne Skill-Tool gelten diese Skills als nicht
   vorhanden.
2. Claude Code nennt beim Laden den Basisordner des Skills. Alle Pfade im Skill gelten relativ dazu. Rate den Ordner
   nicht. Der Weg ist derselbe fuer Skills, auf die eine Regeldatei verweist, auch wenn sie im Repo liegen.
3. Der Hauptkontext waehlt die passenden Dateien und gibt sie als vollstaendige Pfade weiter:
   `{Basisordner}/references/database.md`. Der Sub-Agent liest sie selbst.

**Auswahl.**

- Aus `software-engineering` immer `ground-rules.md`, dazu jede Datei, deren Spalte „Lesen bei“ zum Diff passt.
- Vom Skill der Sprache immer `SKILL.md`, dazu die Dateien unter `references/`, die nach dessen Tabelle passen.

| Im Diff geaendert | Aus `software-engineering`, neben `ground-rules.md` |
|---|---|
| Migration | `database.md` |
| Endpunkt | `interface.md`, `backend-layers.md`, `security.md` |

Das sind Beispiele. Es gilt die Tabelle im Skill.

**Auftrag an den Sub-Agenten**, zusaetzlich zu den Regeldateien:

- **Schwerpunkt sind Regeln, deren „Pruefung“ das Review nennt.**
- **Melde nicht, was Compiler, Linter oder Architekturtest in diesem Repo wirklich pruefen.** Sieh dafuer in der
  Konfiguration von Build und CI nach. Beispiel: Prueft der Linter Parameter auf Neuzuweisung, ist sie kein Befund.
- **Fehlt die genannte Pruefung im Build, pruef die Regel selbst.** Beispiel: Die Regel nennt einen Architekturtest
  auf die Importe, das Repo hat keinen. Dann liest das Review die Importe im Diff. Reine Formatierung bleibt aussen vor.
- **Bestand ausserhalb des Diffs ist kein Befund.**
- **Bei Widerspruch gilt:** Regel des Repos (`CLAUDE.md`, Decision, Regeldatei) vor Sprach-Skill vor
  `software-engineering`. Ein Sprach-Skill geht nur vor, wo er die Abweichung ausdruecklich nennt. Was die vorrangige
  Regel erlaubt, ist kein Befund. Lies dafuer die `CLAUDE.md` des Repos und die Decisions, auf die sie verweist.

**Schwere bei Regeln aus Kern und Sprache:** `muss` bei Fehlverhalten, Datenverlust, Sicherheits- oder
Datenschutzluecke. Sonst `soll` oder `Hinweis`.

Das Ergebnis nennt die gelesenen Dateien aus Kern und Sprache wie die Regeldateien. Fehlt einer der Skills in der
Session, steht auch das dort.

#### Der PR aendert Regeldateien

Trifft der Diff `.claude/review/**`, prueft Schritt 4 zusaetzlich die geaenderten Regeldateien selbst. Sie gelten als
gewaehlt, auch wenn ihre `paths` keine geaenderte Datei treffen. Sonst bliebe eine neue Regeldatei fuer einen Bereich,
den der PR nicht anfasst, ungeprueft. Der Sub-Agent bekommt dafuer auch [`rule-files.md`](references/rule-files.md) als
Pfad. Je geaenderter Regeldatei prueft er:

- **Existiert jedes genannte Beispiel im Repo**: Datei, Funktion, Befehl, Story, Requirement? Ein Beispiel, das es
  nicht gibt, fuehrt den Pruefer in die Irre. Beispiel acme: Nennt `code-api.md` die Funktion `orderOwner(r)` in
  `api/orders.go`, muss sie dort stehen.
- **Parst der `paths`-Kopf** nach [Auswahl](#auswahl-der-regeldateien)?
- **Ist jede Regel am Diff pruefbar** nach [Gute Regeln schreiben](references/rule-files.md#gute-regeln-schreiben)?
- **Gibt es Dubletten** zur `CLAUDE.md`-Hierarchie oder zu einer anderen Regeldatei?

| Mangel an einer Regeldatei | Schwere |
|---|---|
| Regel meldet Falsches oder laesst einen echten Verstoss durch (zu breit, zu eng, falsches Beispiel) | `soll` |
| `paths`-Kopf parst nicht | `soll` |
| Beispiel fehlt | `Hinweis` |
| Dublette zur `CLAUDE.md`-Hierarchie oder zu einer anderen Regeldatei | `Hinweis` |

### 5. Jeden Befund am Code pruefen

Der Hauptkontext oeffnet je Befund die Stelle selbst. Er verwirft, was nicht stimmt: falsche Zeile, Regel falsch
gelesen, im Diff schon behoben. Der Bericht eines Sub-Agenten ist eine Liste von Verdachtsfaellen, kein Ergebnis.

Verworfene Befunde bleiben mit einem Halbsatz Grund im Ergebnis stehen. So meldet die naechste Runde sie nicht neu.

### 6. Ergebnis

Als Tabelle im Chat und als Kommentar auf dem PR, ueber den Weg, den das Repo fuer PR-Kommentare vorsieht:

```
Regeldateien: .claude/review/code.md, .claude/review/code-api.md
Kern: ground-rules.md, interface.md, backend-layers.md, security.md, transactions.md
Sprache: golang (SKILL.md, operation.md, database.md)
Korrektheit: code-review (high)

| Ort | Quelle | Befund | Schwere | Stand |
|---|---|---|---|---|
| api/orders.go:88 | code-api.md: "Der Kunde kommt aus dem Token" | Kunden-ID kommt aus dem Query | muss | offen |
| api/store.go:140 | code-review | Fehler von tx.Commit wird verworfen | muss | offen |
| api/orders.go:31 | ground-rules.md: "gib Abhaengigkeiten von aussen hinein" | time.Now() im Vorgang | soll | offen |
```

**`muss`-Befunde werden vor dem Merge behoben.** Danach laufen die Schritte 3 bis 5 erneut, aber nur fuer die Aenderung
seit dem ersten Review, nicht fuer den ganzen PR. Ergaenz den PR-Kommentar mit dem neuen Stand.

Erst wenn kein `muss` mehr offen ist, ist das Review fertig. Ob und durch wen danach gemerged wird, richtet sich nach
der Absprache zur Aufgabe, nicht nach diesem Skill.

## Auswahl der Regeldateien

Die Regeln eines Repos liegen unter `{repo}/.claude/review/code[-{bereich}].md`. Der Kopf traegt `paths:` als YAML-Liste
von Globs, relativ zum Repo-Root. Gelesen werden:

- jede `code*.md`, deren `paths` **mindestens eine** geaenderte Datei aus Schritt 1 trifft,
- jede `code*.md` ohne `paths`, sie gilt fuer das ganze Repo,
- jede Regeldatei unter `.claude/review/`, die der PR selbst aendert, gleich welche `paths` sie traegt.

**Ein `paths`-Kopf, der nicht parst**, ist selbst ein Befund der Schwere `soll`: kaputtes YAML, `paths` ist keine Liste,
ein Eintrag ist kein String. Lies die Datei **nicht** still als „gilt fuer das ganze Repo“. Sonst bemaengeln Regeln
eines Bereichs den Code eines anderen, und der kaputte Kopf bleibt unsichtbar. Claude Code verhaelt sich bei
`.claude/rules/` anders. Die uebrigen Dateien werden normal gewaehlt.

Format, ein Beispiel und wie du gute Regeln schreibst: [`references/rule-files.md`](references/rule-files.md). Lies die
Datei, wenn du eine Regeldatei anlegst, aenderst oder pruefst.

## Was dieser Skill nicht enthaelt

Kein Projektwissen: keine Pfade, Befehle, Endpunkte oder Regeln eines Repos. Die stehen nur in den Regeldateien des
Repos. Erweitere diesen Skill nicht um sie.
