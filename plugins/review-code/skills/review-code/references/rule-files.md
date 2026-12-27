# Regeldateien

Format, Beispiel und Schreibregeln fuer `{repo}/.claude/review/code[-{bereich}].md`. Welche Datei ein Review liest,
steht in [`SKILL.md`](../SKILL.md#auswahl-der-regeldateien). Fuer `ui*.md` gilt dasselbe, gelesen von `review-ui`.

Alle Beispiele stammen aus dem erfundenen Repo `acme/shop` und zeigen nur die Form. Die Regeln selbst gehoeren immer dem
Repo.

## Format

`code` im Namen sagt, dass `review-code` die Datei liest. `{bereich}` ist frei und nur fuer Menschen. Der Skill kennt
keine Bereichsnamen.

Der Kopf traegt `paths:` als YAML-Liste von Globs, relativ zum Repo-Root, im selben Format wie `.claude/rules/` von
Claude Code. Brace-Expansion ist erlaubt (`**/*.{ts,tsx}`). Eine Datei ohne `paths` gilt fuer das ganze Repo.

**Warum `.claude/review/` und nicht `.claude/rules/`:** Dateien unter `.claude/rules/` laedt Claude Code, sobald eine
passende Datei gelesen oder bearbeitet wird, also in jeder Session im Bereich. Review-Punkte braucht nur das Review.
Unter `.claude/review/` laedt sie niemand von selbst.

## Beispiel

`code-api.md` in `acme/shop`:

```markdown
---
paths:
  - "api/**/*.go"
  - "api/contract/**"
---

# Review: API (Go)

Folgt Skill `golang`; die Punkte dort werden hier nicht wiederholt.

- Der Kunde kommt aus dem Token, nie aus Pfad, Query oder Body.
  Beispiel: `api/orders.go` ruft `orderOwner(r)` vor jedem Zugriff auf den Store.
- Eine neue oder geaenderte Route bringt ihren Vertrag unter `api/contract/` im selben Commit mit.
  Beispiel: `POST /orders` und `api/contract/orders.yaml` im selben Commit.
- Ein Fehler aus dem Store geht nie im Wortlaut an den Client. Der Handler loggt ihn und antwortet
  mit dem Fehlercode aus `api/errors.go`.
```

Ein PR aendert dort Dateien unter `api/` und `web/`. Dann waehlt er:

| Datei | `paths` | Gewaehlt | Grund |
|---|---|---|---|
| `code.md` | keine | ja | gilt fuer das ganze Repo |
| `code-api.md` | `api/**/*.go`, `api/contract/**` | ja | `api/orders.go` geaendert |
| `code-web.md` | `web/**` | ja | `web/src/cart/model.ts` geaendert |
| `code-app.md` | `app/**` | nein | keine Datei unter `app/` geaendert |

## Gute Regeln schreiben

- **Eine Regel je Zeile**, im Imperativ.
- **Am Diff pruefbar.** „Code ist sauber“ ist keine Regel. „Jeder neue Endpunkt prueft das Profil aus dem Token“ ist
  eine: Ein Pruefer kann sie an einer Zeile bejahen oder verneinen.
- **Je Regel ein Beispiel aus dem Repo**: eine Datei, eine Funktion oder ein Commit, der sie einhaelt. Das Beispiel
  zeigt, wie die Regel gemeint ist.
- **Verweisen statt wiederholen.** Was die `CLAUDE.md` des Repos, `software-engineering` oder ein Sprach-Skill
  (`golang`, `react`, `typescript`, `java` …) schon traegt, schreibst du nicht ab. Verweis darauf: „folgt Skill
  `golang`“. Der eingebaute `code-review` liest die `CLAUDE.md` ohnehin. Eine Regel an zwei Stellen veraltet an einer
  davon.
- **Keine Verweise zwischen Regeldateien** („wie in `ui-web.md`“). Ob eine Datei gelesen wird, haengt nur an ihren
  `paths`. Ist die andere Datei im PR nicht gewaehlt, fehlt die Regel still. Was mehrere Bereiche teilen, gehoert in
  eine eigene Datei, deren `paths` alle betroffenen Bereiche umfasst. Beispiel: `ui.md` mit `web/**`, `app/**` und
  `design/states/**` traegt, was Web und App gemeinsam einhalten.
- **`paths` umfasst auch die gemeinsamen Quellen**, aus denen der Bereich liest: Dummydaten, Vertrag, Design-Tokens.
  Sonst waehlt ein PR, der nur die Quelle aendert, keine Datei. Beispiel: `code-api.md` nennt neben `api/**/*.go` auch
  `api/contract/**`.
- **Nur Review-Punkte.** Was in jeder Session beim Bearbeiten gelten muss, gehoert in die `CLAUDE.md` oder nach
  `.claude/rules/`.
