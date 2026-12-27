# Arbeitslog

Ablage: `.docs/project/worklog/{YYYY-MM-DD}.md`, eine Datei je Tag. Ein Tag ohne Eintrag hat keine Datei. Ein Log ueber
mehrere Tage wird schnell zu gross.

```markdown
---
type: worklog
title: Arbeitslog 2026-08-12
updated: 2026-08-12
---

- Kickoff-Gespraech gefuehrt, Protokoll in der Datenhaltung: `2026-08-12-1`
- Change `2026-08-12-article-import` angelegt → `../../changes/2026-08-12-article-import/`
- Eigener PDF-Renderer verworfen → `../decisions/2026-08-12-no-custom-pdf-renderer.md`
```

- **Schreib grob und verweisend.** Ein bis zwei Zeilen je Punkt: was passiert ist, und wo es ausformuliert steht (ADR,
  Change, Spec).
- **Die Begruendung gehoert nicht hierher.** Willst du mehr schreiben, leg einen ADR an und verlink ihn. Steht das Warum
  zweimal, altert die Fassung im Log zuerst, und niemand merkt, welche gilt.
- **Halt fest, was der Diff nicht zeigt**: warum abgebrochen, was gesagt, welche Sackgasse probiert wurde. Auch das nur
  als Notiz mit Verweis. Der Log ersetzt kein `git log`.
