# Datensaetze

Ein Datensatz **existiert** (Person, Termin), eine Entscheidung **begruendet**. `records/` ist Fundus wie `project/`:
Er entsteht in jeder Phase und wird von ueberall verlinkt. Was nicht neben der Arbeit liegt, wird selten gepflegt.

**Der Zweig ist je Ebene freigeschaltet, nicht ueberall an.** Der Schalter `records: true` steht im Frontmatter der
`.docs/README.md`:

```yaml
---
type: index
title: Wissens-Layer von acme/shop
updated: 2026-08-12
lang: de
records: true
---
```

Ohne ihn gehoeren Datensaetze nicht in `.docs/`. Er richtet sich an Menschen und Agenten: Die Pruefung liest ihn nicht,
sie sieht nur nach, ob es den Ordner `records/` gibt. Wer einen Tracker hat, behaelt ihn. Bei mehreren Ebenen vererbt
der Schalter wie `lang:`, siehe [`levels.md`](levels.md).

**Vergib eine Adresse einmal, danach ist sie eingefroren.** Bei einer Person ist es der Dateiname, bei einem Termin die
Id des Themenblocks. Ein aus dem Titel abgeleiteter Name wuerde mit dem Titel wandern.

## records/persons/{vorname}-{nachname}.md

```markdown
---
type: person
title: Max Mustermann
updated: 2026-08-30
company: example-foods   # optional
---

Was fuer die Arbeit mit dieser Person zaehlt — Rolle, Zustaendigkeit, Erreichbarkeit.
```

`max-mustermann.md` wird als `max-mustermann` referenziert. Ein eigenes `id:` gibt es nicht, es koennte vom Dateinamen
abweichen.

## records/meetings/{YYYY-MM-DD}-{slug}.md

```markdown
---
type: meeting
title: Kickoff Artikelimport
updated: 2026-08-11
date: 2026-08-11
company: example-foods     # bei rein internen Terminen der eigene Name
internal: false            # true = nur eigene Teilnehmer
channel: meeting           # meeting | call | mail
participants: [max-mustermann, erika-musterfrau]
projects: [article-import]
status: captured | processed
---

### EXA-2026-08-11-1 — Artikelstammdaten-Import

Was besprochen wurde. Ein Block je Thema, damit eine Entscheidung genau darauf zeigen kann.
```

- **Ein Themenblock heisst `{KUERZEL}-{YYYY-MM-DD}-{n}`**, das Kuerzel aus 2 bis 4 Grossbuchstaben, hier `EXA` fuer
  `example-foods`. Ein anderes Kuerzel erkennt die Pruefung nicht.
- **Nummerier Bloecke nie um** und vergib keine Nummer neu, auch wenn ein Block gegenstandslos wird.
- **Eine Entscheidung nennt den Block in `origin:`.** So fuehrt der Weg vom Termin zur Entscheidung und zurueck, ohne
  dass ein Satz zweimal steht.
- **`status: processed` gilt erst**, wenn jeder Block in einem Change gelandet oder als Entscheidung mit
  `status: rejected` abgelegt ist.

Wie du ein Gespraech erfasst, steht im Skill `meeting`, falls vorhanden.

## Pruefung

| Richtung | Haerte |
|---|---|
| `origin:` loest auf einen Block auf, `participants:` loest auf eine Person auf | **bricht den Lauf** |
| ein Block hat Folgen: ein Change oder eine Entscheidung mit `status: rejected` | wird gezaehlt, ohne Schwelle |

Waeren beide Richtungen hart, stuende der Lauf am ersten Tag rot. In `origin:` zaehlt nur, was wie ein Themenblock
aussieht. Andere Werte bleiben ungeprueft, etwa `rekonstruiert`. Die Mechanik steht im Skill `traceability`, falls
vorhanden.

## Was auch hier nicht hineingehoert

- Kaufmaennisches: Zeiten, Rechnungen, Angebote. Das gehoert in den Tracker.
- Personenbezogenes ohne Arbeitsbezug.
