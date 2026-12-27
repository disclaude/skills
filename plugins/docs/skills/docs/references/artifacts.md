# Veroeffentlichte Seiten

Eine veroeffentlichte Seite hat Publikum: ein Bericht, ein Architekturbild, eine Uebersicht hinter einem Link. Leg sie
**zusaetzlich** hier ab. Veroeffentlichtes kann ablaufen oder ersetzt werden. Die Kopie hier bleibt und hat eine
Geschichte. Wie du veroeffentlichst, steht im Skill `artifacts`, falls vorhanden.

```
.docs/artifacts/{YYYY-MM-DD}-{slug}/
├── note.md      Adresse, Sichtbarkeit, Anlass
└── page.html    das Veroeffentlichte, unveraendert
```

## note.md

```markdown
---
type: artifact
title: Bestellablauf im Ueberblick
updated: 2026-09-03
artifact_id: V1StGXR8_Z5jdHi6B-myT
url: https://example.com/private/artifact/V1StGXR8_Z5jdHi6B-myT
visibility: private | public
source:              # relativer Pfad auf die Note, aus der die Seite entstand; leer, wenn keine
---

Wofuer die Seite gebaut wurde und wer sie bekommen hat. Zwei bis drei Saetze — nicht der Inhalt der
Seite, der steht nebenan.
```

- **`page.html` traegt kein Frontmatter.** Alle Angaben stehen in der `note.md`.
- **Ersetz beim Nachbessern den Eintrag mit derselben `artifact_id`**, veroeffentliche nicht ein zweites Mal. Sonst
  zeigt der zuerst verschickte Link auf die alte Fassung.
- **Zieh `visibility:` und `url:` gemeinsam nach.** Wechselt die Sichtbarkeit, kann sich die Adresse aendern, etwa von
  `/private/` zu `/public/`. Sonst zeigt die Note auf einen toten Link.

## Was hineingehoert

Die Frage ist nicht „ist es HTML?“, sondern „entsteht es auf Knopfdruck neu?“.

| Fall | Ablage |
|---|---|
| Von Hand gesetzt, nicht wiederherstellbar, etwa ein gezeichnetes Architekturbild | `artifacts/` |
| Aus einer Note gerendert | nicht ablegen, neu erzeugen |
| Ausgabe eines Werkzeugs, etwa `graphify-out/` | nie |

Hast du kein Werkzeug zum Veroeffentlichen, entsteht kein Eintrag. Berichte dann im Terminal oder leg eine Datei ab.
