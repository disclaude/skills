---
name: docs
version: 1
description: 'Wo Wissen in `.docs/` liegt und wie jede Note aussieht: Entscheidung (ADR), Arbeitslog, Recherche, Person, Meeting, veroeffentlichte Seite, dazu Ordnersatz und Frontmatter. Vor jeder neuen oder geaenderten Note laden. Triggers auf .docs/, Entscheidung festhalten, "wir haben entschieden", ADR, Arbeitslog, Notiz ablegen, "wo gehoert das hin", "warum haben wir das so gemacht".'
---

# docs

Der Wissens-Layer eines Repos liegt in `.docs/`. Dieser Skill sagt, **wo** eine Note liegt und **wie** sie aussieht.
Der Normalfall ist ein Repo mit einem `.docs/`.

## Wo gehoert es hin

Die erste zutreffende Zeile gewinnt.

| Was | Ablage |
|---|---|
| Datensatz: Person, Firma, Termin, Projekt, Todo, erfasste Zeit | Datenhaltung des Teams |
| Wissen ueber ein Repo hinaus oder zur eigenen Arbeitsweise | [`references/levels.md`](references/levels.md) |
| Wissen zu genau einem Repo | `.docs/` dieses Repos |

- **Welche Datenhaltung das ist**, etwa ein CRM oder Tracker, steht in der `CLAUDE.md`. Ausnahme: Mit `records: true`
  liegen Personen und Termine in [`records/`](references/records.md).
- **Trenn Datensatz und Dokument.** Beispiel: Ein Gespraech klaert eine Architekturfrage. Der Termin kommt in die
  Datenhaltung, die Entscheidung als ADR in `project/decisions/`. Nicht nur eins von beiden, nicht dasselbe zweimal.
- **Ein Repo, ein `.docs/`**, auch mit mehreren Projekten in Unterordnern. Den Projektbezug traegt das Frontmatter,
  nicht der Pfad. Beispiel: `projects: [checkout]` in `acme/shop`.
- **Der Punkt gehoert dazu.** `docs/` ohne Punkt ist ausgelieferte Produktdokumentation. Liegt der Layer noch in
  `docs/`, gilt er dort bis zur Umbenennung.
- **Nenn den Pfad beim Suchen.** `rg` ohne `--hidden`, `*` und `ls` ohne `-a` ueberspringen Ordner mit Punkt. Auch
  Muster in `.dockerignore` oder `.prettierignore` muessen `.docs/` nennen.
  Beispiel: `rg "status: rejected" .docs/project/decisions/`.

## Ordnersatz und Pipeline

```
.docs/
├── README.md                         Index
├── project/                          FUNDUS
│   ├── worklog/{YYYY-MM-DD}.md         eine Datei je Tag
│   ├── decisions/                      ADRs, auch abgelehnte
│   ├── research/                       selbst Erhobenes
│   └── sources/                        fremd Geliefertes
├── records/                          FUNDUS, nur mit records: true
├── artifacts/{YYYY-MM-DD}-{slug}/    FUNDUS, was veroeffentlicht wurde
├── design/{app}/                     QUELLEN, nur wo eine Oberflaeche entworfen wird
├── wayfinding/{YYYY-MM-DD}-{slug}/   PIPELINE 1, Weg ist unklar
│   ├── map.md                          Karte
│   └── tickets/{nr}-{slug}.md          je praezise stellbarer Frage ein Ticket
├── changes/{YYYY-MM-DD}-{slug}/      PIPELINE 2, laufendes Vorhaben
├── archive/{YYYY-MM}/                PIPELINE 3, abgeschlossene Changes
└── specs/                            PIPELINE 4, was das System heute tut
    ├── glossary.md                     Begriffe: deutsch, englisch, Bedeutung
    └── {capability}/spec.md
```

- **Die Pipeline laeuft in eine Richtung.** Ein Change beginnt erst, wenn der Weg feststeht. Die Ist-Spec aendert sich
  nur beim Archivieren. Trifft ein Change auf Ungeklaertes, eroeffnet er eine neue Wegfindung, statt die Frage im
  Proposal zu parken.
- **Der Fundus ist keine Station.** Er entsteht in jeder Phase und wird von ueberall verlinkt.
- **Sieh vor jedem neuen Vorhaben `project/decisions/` nach `status: rejected` durch.**
- **Leg den Satz vollstaendig an**, `records/` und `design/` erst bei Bedarf. Eine `.gitkeep` verschwindet mit der
  ersten echten Note.
- **Erfinde keinen weiteren Ordner.** Ordne ein: Station oder Fundus? Passt beides nicht, ist es fast immer eine
  Entscheidung, ein Eintrag im Arbeitslog oder ein Datensatz. Beispiel: Statt in `plans/` beginnt ein Vorhaben mit
  unklarem Weg in `wayfinding/`, wird `changes/` und endet in `archive/`.

## Gemeinsames Frontmatter

Jede Note traegt mindestens:

```yaml
---
type: decision               # ein Wert aus der Liste unten
title: Kurztitel
updated: 2026-08-12          # letzte inhaltliche Aenderung
---
```

- `type:` ist `index`, `decision`, `spec`, `change`, `worklog`, `map`, `ticket`, `person`, `meeting`, `research`,
  `source`, `artifact` oder `archive`.
- `index` traegt nur die `.docs/README.md`. Nur dort stehen auch `lang:` und `records:`. Beispiel: `lang: de` fuer
  deutschen Inhalt, ohne Angabe `en`. `records: true`, wo Datensaetze im Repo liegen.
- `research` steht in `project/research/`, `source` in `project/sources/`.
- `map` traegt die `map.md` einer Wegfindung, `ticket` jede Datei unter `tickets/`.
- `artifact` traegt nur die `note.md` neben einer veroeffentlichten Seite.
- `archive` traegt eine Konzept-Note im Archiv, deren Gegenstand es nicht mehr gibt. Sie hat kein `status:`.
- Ein Change behaelt im Archiv `type:` und bekommt den Endzustand `status: fulfilled`, ein verworfener `rejected`. Ein
  stehen gebliebenes `active` ist dort ein Fehler. Aeltere Changes mit `done` oder `superseded` bleiben gueltig.
- Eine fertige Karte bekommt `status: done` und bleibt in `wayfinding/`. Ins Archiv wandern nur Changes.
- Dateinamen in `kebab-case.md`, datierte Notes mit `{YYYY-MM-DD}-` davor.

**Struktur ist immer englisch, der Inhalt folgt `lang:`.** Struktur sind Ordner- und Dateinamen, Schluessel und Werte im
Frontmatter, Marker und jede Ueberschrift aus einer Vorlage. Beispiel: `## Context` steht in jedem ADR und bleibt
englisch. `## Befund: Import bricht bei Umlauten` ist frei gewaehlt und folgt `lang:`. Auch Szenario-Woerter
(`WENN`/`DANN`/`UND`) und Modalverben (`muss`/`wird`/`kann`) einer Spec folgen `lang:`, denn sie stehen im Satz.

## Templates je Typ

Lies nur die Datei, die du brauchst.

| Note | Detail | Lesen bei |
|---|---|---|
| Entscheidung | [`references/decision.md`](references/decision.md) | ADR anlegen, `status:` aendern |
| Arbeitslog | [`references/worklog.md`](references/worklog.md) | Eintrag fuer heute |
| Karte und Ticket | Skill `wayfinder`, falls vorhanden | unklarer Weg, offene Frage |
| Person und Meeting | [`references/records.md`](references/records.md) | `records: true`, `origin:`, `participants:` |
| Veroeffentlichte Seite | [`references/artifacts.md`](references/artifacts.md) | nach dem Veroeffentlichen |
| Quellen einer Oberflaeche | [`references/design.md`](references/design.md) | Datei unter `design/{app}/` |
| Mehrere Repos | [`references/levels.md`](references/levels.md) | Workspace, Sub-Bereich, Vererbung von `lang:` |
| Spec und Change | Skill `spec`, falls vorhanden | Anforderung, Vorhaben, Archivieren |

Ort und Frontmatter gelten auch ohne die anderen Skills.

## Was nicht hineingehoert

- **Datensaetze ohne `records: true`.** Haeufigster Fehlgriff: eine Notiz zum Ansprechpartner in `project/`. Mit
  `records: true` liegen sie in `records/` und nirgends sonst.
- **Kaufmaennisches**: Zeiten, Rechnungen, Angebote, Projekte als Auftrag. Auch nicht mit `records: true`.
- **Geheimnisse**: Zugangsdaten, Inhalt einer `.env`. Nie.
- **Daten eines anderen Kunden** in einem Repo, das mehrere buendelt.
- **Personenbezogenes ohne Arbeitsbezug**: Privatadresse, Geburtstag, Gesundheit. Auch nicht in der Datenhaltung.
- **Ausgaben von Werkzeugen**, etwa `graphify-out/`. Erzeug sie neu.
- **Anweisungen.** „Such in dieser Reihenfolge“ wird ein Skill, denn dort laedt es als Anweisung. „Das kam beim Messen
  heraus“ bleibt in `project/research/`.

## Diagramme

Aendert sich das Bild mit dem Code, nimm mermaid in der `.md`, etwa fuer ein Datenmodell. Wird es einmal gebaut und dann
gezeigt, nimm den Skill `diagram-design`, falls vorhanden, etwa fuer eine Praesentation.

## Pflege

1. **Schreib waehrend der Arbeit**, nicht am Ende. Entscheidung, Trade-off, Workaround und Muster gehoeren sofort in die
   passende Note, nicht nur in Commit-Message oder Chat.
2. **Zieh die Note im selben Arbeitsschritt nach**, wenn eine Code-Aenderung sie falsch macht. Eine veraltete Note
   schadet mehr als eine fehlende.
3. **Verweise als relativer Pfad in Backticks**, etwa `../../specs/order/spec.md`. Code-Dateien in Backticks, URLs als
   Markdown-Link. In die Datenhaltung verweist eine ID, kein Pfad.
4. **Stell alte `[[…]]`-Verweise beim naechsten Anfassen um**, nicht in einem eigenen Durchgang.
