# Entscheidung

Ablage: `.docs/project/decisions/{YYYY-MM-DD}-{slug}.md`

```markdown
---
type: decision
title: Retry-Strategie fuer den Zahlungsdienst
updated: 2026-08-12
status: draft | accepted | superseded | rejected | revoked
superseded_by: 2026-09-02-payment-queue.md   # nur bei status: superseded
origin: []          # ID des Ausloesers, falls vorhanden (z.B. Meeting-Themenblock)
---

## Context

Was war die Lage, welche Kraefte standen gegeneinander.

## Decision

Ein Satz, aktiv, im Praesens.

## Rationale

Warum diese und nicht die Alternativen. Alternativen benennen.

## Consequences

Was wird dadurch leichter, was schwerer.
```

## status

| Wert | Bedeutung | Pflicht |
|---|---|---|
| `draft` | Richtung steht, Tragfaehigkeit noch nicht bewiesen | Ereignis nennen, auf das sie wartet |
| `accepted` | gilt | |
| `superseded` | galt oder war abgelehnt, eine andere Entscheidung loest sie ab | `superseded_by:` nennt den Nachfolger |
| `rejected` | trat nie in Kraft | dauerhafte Begruendung |
| `revoked` | galt, gilt nicht mehr, ohne Nachfolger | |

- **`rejected` ist der wichtigste Wert.** Er sagt: Das hatten wir schon, und aus diesem Grund verworfen. Kein `git log`
  beantwortet das. „Gerade keine Zeit“ ist eine Verschiebung, keine Ablehnung, und gehoert nicht hierher.
- **`draft` ist kein Dauerzustand.** Schreib auf, wie sie mit dem Ereignis zu `accepted` oder `rejected` wechselt.
  Beispiel: „Wartet auf die Datenschutzberatung. Stimmt sie zu, `accepted`, sonst `rejected`.“ Kann niemand das
  Ereignis nennen, ist die Entscheidung unerledigt, nicht dokumentiert.
- **`active` ist kein eigener Wert**, sondern ein aelteres Wort fuer `accepted`. Setz es beim Uebernehmen um.

## origin

`origin:` nennt IDs, keine Pfade. So traegt der Verweis auch ueber Repo-Grenzen.
Beispiel: `origin: [EXA-2026-08-11-1]` zeigt auf einen Themenblock, siehe [`records.md`](records.md).
