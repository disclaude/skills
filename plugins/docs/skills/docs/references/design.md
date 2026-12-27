# Quellen einer Oberflaeche

Unter `.docs/design/{app}/` liegen die Quellen eines Entwurfs. Ein Werkzeug baut daraus eine Seite, wie aus Code ein
Programm entsteht. Format, Vorgehen und Befehle stehen im Skill `design`, falls vorhanden. Hier steht nur, was dort
liegt, damit niemand es fuer eine Note haelt oder woanders ablegt.

| Was | Wo unter `design/{app}/` | Inhalt |
|---|---|---|
| Bildschirm | `screens/*.json` | ein sichtbarer Zustand der App, seine Kennung wird nie neu vergeben |
| Flow | `flows/*.json` | Usecase, Aktionen und Verbindungen, Kennungen im selben Namensraum |
| Design-Karte | `cards/{id}/card.md` | was abgenommen wird: Layout-Entscheidung oder Aktion |
| Uebriges | `design.json`, `tokens.json`, `components/`, `board/layout.json` | Manifest, Werte, Bausteine, Anordnung |
| Formatfragen | `questions.md` | nur, wenn das Manifest sie unter `questions` nennt |

- **Weder Fundus noch Station.** Der Ordner entsteht erst, wenn ein Repo eine Oberflaeche entwirft.
- **Das Frontmatter dieses Layers gilt hier nicht.** `card.md` hat eigene, feste Schluessel und kein `type:`. Ihre
  Abschnitte sind fest deutsch, eine Ausnahme von der englischen Struktur.
- **Eine Design-Karte ist keine Karte der Wegfindung.** Sie nennt Bildschirme bei ihrer Kennung und besitzt keine
  Bilder. Offene Fragen eines Vorhabens fuehrt `map.md` mit `type: map`.
- **Das Werkzeug liegt nicht im Layer**, sondern unter `bin/design/`.
- **Die gebaute Seite liegt nicht hier.** Veroeffentlicht gehoert sie in `artifacts/`, siehe
  [`artifacts.md`](artifacts.md). Bilder eines Browser-Laufs unter `design/shots/` ignoriert git.
