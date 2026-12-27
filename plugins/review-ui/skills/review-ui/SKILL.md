---
name: review-ui
version: 3
description: 'Jede sichtbare Aenderung (Web, SwiftUI) vor dem Merge am Bild pruefen: Story je Zustand, Bilder 1280 und 390 px hell und dunkel, Vergleich mit dem Entwurf, Abnahmeseite, Merge erst nach dem Ja des Users zu den Bildern. Triggers auf UI-Review, Sichtpruefung, Screenshots, Entwurf gegen Ist, Storybook-Abdeckung, Abnahme der Bilder, "sieht es aus wie der Entwurf", UI-PR mergen.'
---

# review-ui

Eine sichtbare Aenderung ist erst geprueft, wenn jemand das Ergebnis **gesehen** hat: neben dem Entwurf, in allen
Zustaenden, auf beiden Breiten, hell und dunkel. Ein gruener Build, gruene Tests und ein Bericht „Screenshots erstellt“
belegen das nicht.

Projektfakten stehen nicht hier. Wo die Dummydaten liegen, welcher Befehl die Bilder macht und wo der Entwurf steht,
sagt die Regeldatei des Repos.

## Wann

- **Jede sichtbare Aenderung vor dem Merge**: Web, SwiftUI, jede andere Oberflaeche. Sichtbar ist auch eine Aenderung,
  die nur Abstaende, Farben, Texte oder ein Icon betrifft.
- **Nachtraeglich fuer einen gemergten Stand** (Audit), etwa wenn ein UI-PR ohne diese Pruefung durchlief. Dann wartet
  kein Merge mehr, aber Abnahmeseite und Ja sind dieselben.

Der **Code** einer UI-Aenderung durchlaeuft zusaetzlich den Skill `review-code`. Dieser Skill prueft das Bild, nicht den
Code.

## Regeldateien

Die Regeln eines Repos liegen unter `{repo}/.claude/review/ui[-{bereich}].md`. Der Kopf traegt `paths:` als YAML-Liste
von Globs, relativ zum Repo-Root. Gelesen werden:

- jede `ui*.md`, deren `paths` mindestens eine geaenderte Datei trifft,
- jede `ui*.md` ohne `paths`, sie gilt fuer das ganze Repo,
- jede `ui*.md`, die der PR selbst aendert.

Ein `paths`-Kopf, der nicht parst, ist ein Befund der Schwere `soll`: kaputtes YAML, `paths` ist keine Liste, ein
Eintrag ist kein String. Lies die Datei nicht still als „gilt fuer das ganze Repo“. Die uebrigen Dateien werden normal
gewaehlt.

Format und Auswahl sind dieselben wie bei `code*.md`. Wie du gute Regeln schreibst, steht im Skill `review-code`.

Eine `ui`-Regeldatei nennt, was der Skill nicht wissen kann:

| Punkt | Wofuer |
|---|---|
| Quelle der Dummydaten | Format und Ort der Zustaende je Komponente oder Seite |
| Katalog | Storybook-Pfad bzw. Swift-Katalog, wo je Zustand ein Eintrag liegt |
| Pflichtzustaende | was jede Seite ueber das Minimum (leer, laedt, Fehler, gefuellt) hinaus zeigen muss |
| Befehle fuer die Bilder | welcher Befehl des Repos welche Bilder wohin schreibt |
| Ort des Entwurfs | Datei oder Befehl, aus dem die Entwurfsbilder kommen |
| Grenzen der Plattform | was in welcher Umgebung nicht geht (Beispiel: Simulator nur auf dem Mac) |
| Breiten der Plattform | nur wenn die Plattform 1280 und 390 px nicht kann: ihre Breiten und der Grund |

Ein ausgefuelltes Beispiel: [`references/rule-file-example.md`](references/rule-file-example.md). Lies es, wenn du eine
`ui`-Regeldatei anlegst oder aenderst.

## Ablauf

### 1. Abdeckung zuerst

Bestimm aus dem Diff (`git diff --name-only origin/{base}...HEAD`) die geaenderten Seiten und Komponenten. `{base}` ist
der Ziel-Branch des PRs, meist `main`. Lies je Stueck die Zustaende aus der Dummydaten-Quelle der Regeldatei.

**Jede Seite und jede Komponente braucht eine Story bzw. einen Katalog-Eintrag je Zustand, mit Dummydaten.** Seiten
haben mindestens die Zustaende leer, laedt, Fehler und gefuellt. Dazu kommen ihre fachlichen Zustaende und die
Pflichtzustaende der Regeldatei.

Fehlt etwas, wird es **zuerst nachgezogen, im selben PR**: Dummydaten, dann Story bzw. Katalog-Eintrag. Erst dann
entstehen Bilder. Fotografiert werden kann nur, was als Story existiert. Ein geaenderter Bildschirm ohne Story je
Zustand ist ein Befund, kein Detail fuer spaeter.

### 2. Bilder

Mach sie nach der letzten Aenderung am Code, je Bildschirm und Zustand **1280 und 390 px, hell und dunkel**, mit den
Befehlen der Regeldatei. Bilder von einem frueheren Stand zaehlen nicht.

**Andere Breiten** gelten nur, wenn eine Plattform 1280 oder 390 px nicht kann. Beispiel: Der Simulator bietet 375 statt
390 pt. Dann legt die Regeldatei dieser Plattform ihre Breiten fest und nennt den Grund. Bilder in diesen Breiten sind
kein Befund. Hell und dunkel gelten trotzdem. Weicht eine Session ohne solche Zeile von 1280 und 390 px ab, ist das ein
Befund.

**Langer Lauf:** Dauert er laenger als 15 Minuten, gilt der Skill `background-supervision`, falls vorhanden. Sonst sieh
alle 15 Minuten nach, ob neue Bilder entstehen, und zwar dort, wo das Werkzeug schreibt: im Container, nicht im
Zielordner auf dem Host. Ohne Fortschritt: beenden, Ursache suchen, hoechstens einmal neu starten.

### 3. Vergleich

Ein frischer `opus`-Sub-Agent bekommt die Bilder Ist, die Bilder Entwurf und die gewaehlten Regeldateien. Er bekommt
**nicht** die Schlussfolgerung oder Zusammenfassung der umsetzenden Session. Er liefert je Bildschirm die Abweichungen,
gegliedert nach Layout, Abstand, Typografie, Farbe, Zustand, Text und Icon, je mit Bildpaar und Ort im Bild.

Danach **liest der Hauptkontext die Bilder selbst**, jedes einzelne. Das Read-Werkzeug zeigt Bilder. Er prueft die
Liste, verwirft, was nicht stimmt, und ergaenzt, was fehlt. Der Bericht eines Sub-Agenten ersetzt den eigenen Blick
nicht. Im Ergebnis steht getrennt, was der Hauptkontext selbst gesehen hat und was nur der Sub-Agent gemeldet hat.

### 4. Abnahmeseite

Sie zeigt je Bildschirm Entwurf und Ist nebeneinander, hell und dunkel, 1280 und 390 px bzw. die Breiten der Regeldatei.
Darunter stehen die Abweichungen. So kommt sie zum User, der erste vorhandene Weg gilt:

1. ueber den Skill `artifacts`, falls vorhanden,
2. ueber den Weg, den das Projekt zum Veroeffentlichen vorsieht,
3. als Datei, deren vollstaendigen Pfad du nennst.

Der Link, bei einer Datei der Pfad, steht als Kommentar im PR und in der Nachricht an den User. PR-Kommentare gehen
ueber den Weg, den das Repo dafuer vorsieht.

Nach einer Nachbesserung entstehen neue Bilder (Schritt 2), und der Vergleich laeuft fuer die geaenderten Bildschirme
erneut (Schritt 3). Aktualisier **dieselbe Seite**, leg keine neue an. Der User behaelt einen Link.

### 5. Merge erst nach dem ausdruecklichen Ja des Users zu den Bildern

Das gilt auch, wenn die Aufgabe sonst ohne Rueckfrage gemerged werden darf. Kein Ja sind:

- ein gruener Build,
- „mach fertig“,
- „sieht gut aus“ zu etwas anderem als den Bildern,
- das Ausbleiben einer Antwort.

Ist die Antwort mehrdeutig, frag nach, ob die Bilder damit abgenommen sind.

**Ausnahme: bestanden ohne Abweichung.** Das Ja entfaellt, wenn beides zutrifft:

- review-ui ist bestanden: Abdeckung vollstaendig, Bilder vom letzten Stand, kein offener Befund.
- Der Vergleich mit dem Entwurf zeigt nach eigenem Blick des Hauptkontexts keine Abweichung. Gibt es fuer einen neuen
  Zustand keinen Entwurf, zaehlt der Vergleich gegen die bestehenden Stories bzw. Katalog-Eintraege.

Die Abnahme steht dann als Kommentar im PR: der Link zur Abnahmeseite und der Satz, dass review-ui bestanden ist und der
Vergleich keine Abweichung zeigt. Ob und durch wen danach gemerged wird, richtet sich nach der Absprache zur Aufgabe.

Das Ja bleibt noetig, wenn eine Abweichung bleibt, die Umsetzung bewusst vom Entwurf abweicht oder review-ui nicht
bestanden ist.

### 6. Plattform fehlt

Kann die Session fuer eine Plattform keine Bilder machen, meldet sie deren Sichtpruefung als **offen**, nie als
„geprueft“ und nie als „nicht noetig“. Beispiel: SwiftUI ohne Mac, der Simulator laeuft nur dort. Die Schritte 1 und 3
bis 5 laufen fuer die uebrigen Plattformen normal.

review-ui ist damit nicht bestanden. Der Merge wartet auf das Ja des Users. Sag dabei, dass die Entscheidung fuer diese
Plattform ohne Bild faellt.

## Wenn etwas fehlt

**Kein Entwurf vorhanden:** Vergleich gegen den vorherigen Stand, mit Bildern von `{base}` und denselben Befehlen.
Ergebnis und Abnahmeseite benennen das ausdruecklich: „Vergleich gegen `main`, kein Entwurf“. Sonst nimmt jemand eine
Entwurfstreue an, die nicht geprueft wurde. Die Ausnahme aus Schritt 5 greift dann nicht, der Merge wartet auf das Ja.

**Keine Regeldatei vorhanden:** Das Ergebnis nennt „keine Regeln unter `.claude/review/`“. Such Katalog, Dummydaten und
Bildbefehle selbst. Die Befehle des Repos stehen in dessen `CLAUDE.md`. Schlag vor, was davon in eine `ui`-Regeldatei
gehoert. Fehlt ein Weg zu Bildern ganz, ist die Sichtpruefung offen, und Schritt 5 gilt trotzdem.

## Was dieser Skill nicht enthaelt

Kein Projektwissen: keine Pfade, Befehle, Komponenten oder Entwuerfe eines Repos. Die stehen nur in den Regeldateien des
Repos. Erweitere diesen Skill nicht um sie.
