# Eigener Server mit artifact-cli

Voraussetzung: `ARTIFACT_CLI_BASE_URL` ist gesetzt, hier `https://artifacts.example.com`. Ohne sie rufst du das CLI
nicht auf. Wie es installiert wird, steht in der CLAUDE.md oder beim Betreiber des Servers.

```bash
artifact-cli publish bericht.html --title="Bericht Mai"              # neu, privat
artifact-cli publish bericht.html --id=V1StGXR8_Z5jdHi6B-myT         # dieselbe Seite ersetzen
```

Die Adresse steht auf stdout, Kennung und Sichtbarkeit stehen auf stderr. Lies beides.

## Kommandos

| Kommando | Wirkung |
|---|---|
| `publish <datei.html> [--title=] [--visibility=] [--retention=] [--id=]` | Seite anlegen, mit `--id` ersetzen |
| `list` | Seiten mit Kennung, Titel, Sichtbarkeit, Ablauf |
| `visibility <id> <public\|private>` | Sichtbarkeit wechseln, gibt die Adresse aus |
| `delete <id>` | Seite loeschen, ohne Rueckfrage |
| `image upload <datei> [--title=] [--content-type=] [--visibility=] [--retention=]` | Bild hochladen |
| `image compress <datei> [--out=]` | nur lokal: WebP neben die Datei schreiben |
| `file upload <datei> [--content-type=] [--visibility=] [--retention=]` | beliebige Datei hochladen |
| `image list`, `file list` | Eintraege mit Adresse und Ablauf |
| `image visibility …`, `file visibility …` | wie bei Seiten |
| `image delete <id>`, `file delete <id>` | wie bei Seiten |
| `paste create <datei\|-> [--visibility=] [--retention=]` | Text verschluesselt teilen, `-` liest stdin |
| `paste visibility <id> <public\|private>` | wie bei Seiten |
| `drop create [--ttl=24h]`, `drop list`, `drop revoke <id>` | Drop-off-Links, siehe unten |
| `version`, `--help` | Version, Hilfe |

- **Schreib Optionen immer mit `=`.** `--id=` ohne Wert legt eine neue Seite an, statt die alte zu ersetzen.
- **Pruef die Schreibweise.** Unbekannte Optionen, etwa `--visibilty=public`, uebergeht das CLI ohne Meldung.
- Ruf das CLI mit seinem Namen auf, nicht mit vollem Pfad. Sonst greift eine Freigabe wie `Bash(artifact-cli:*)` nicht.
- `publish` nimmt eine Datei, keinen HTML-Text.
- Fuer Pastes gibt es kein `list` und kein `delete`.

## Sichtbarkeit

- Erlaubt sind `private` und `public`. Lass `--visibility` weg und pruef auf stderr, dass `(private)` dasteht. Den
  Standard setzt der Server.
- Wer eine private Seite sehen kann, legt der Betreiber fest. Sag dem User, dass ein privater Link bei anderen
  womoeglich nicht aufgeht.
- `--visibility`, `--title` und `--retention` wirken beim Ersetzen mit `--id` nicht. Wechsle die Sichtbarkeit mit
  `visibility`.
- **Der Wechsel kann die Adresse aendern.** Verschick danach die neu ausgegebene.
- Ein privates Bild in einer oeffentlichen Seite kann beim Empfaenger fehlen. Bette Bilder als `data:`-URI ein oder
  gib ihnen dieselbe Sichtbarkeit.

## Aufbewahrung

- `--retention` kennt genau `7d`, `1m`, `6m` und `24m`. Ohne Angabe gilt der Standard des Servers fuer diese Art.
- Den Ablauf zeigt die Spalte `EXPIRES` in `list`. Nenn ihn, wenn der Link laenger halten soll.
- Das CLI kann eine Frist nachtraeglich nicht aendern.
- Jeder Upload hat seine eigene Frist. Gib einem verlinkten Bild mindestens die Frist der Seite.

## Groesse

- Das CLI prueft keine Groesse. Die Grenze setzt der Server. Eine Ablehnung erscheint als
  `server returned HTTP <Status>: <Grund>`.
- JPEG, PNG und GIF verkleinert `image upload` vorher zu WebP: hoechstens 1600 px an der laengeren Kante, Qualitaet 80,
  ohne Metadaten. Dafuer braucht es `cwebp`, fuer GIF `gif2webp`. GIFs ueber 1600 px verkleinert es nicht.
- Geht das nicht, laedt es das Original hoch und schreibt den Grund auf stderr.
- Mit `--content-type=` bleibt das Bild unveraendert. Brauchst du exakte Pixel, nimm `file upload`.

## Paste und Drop-off-Link

- **Paste**: Das CLI verschluesselt lokal. Der Schluessel steht nur im Link hinter `#`. `paste visibility` gibt die
  Adresse ohne Schluessel aus. Haeng ihn aus dem ersten Link wieder an.
- **Drop-off-Link**: Jemand anderes liefert dir darueber genau einmal etwas. Ohne `--ttl` bestimmt der Server die
  Dauer. `--ttl` nimmt Stunden und Minuten, etwa `72h` oder `30m`, aber keine Tage.
- **Gib den Link aus `drop create` sofort weiter.** Er erscheint genau einmal. Ohne den Teil hinter `#` ist eine
  darueber gelieferte Paste nicht mehr lesbar.
- `drop list` zeigt, ob ein Link benutzt oder widerrufen ist, und was ankam, als `art:kennung`.

## Falle: Der Link endet auf `_` oder `-`

Terminal und Markdown schneiden das letzte Zeichen oft ab. Der User landet dann auf
„nicht gefunden“. Haeng in diesem Fall `?v=1` an, bei einer Paste vor dem `#`:

```
https://artifacts.example.com/private/artifact/sW5Cfz7UeGmZYsDLmmh0_?v=1
https://artifacts.example.com/private/paste/sW5Cfz7UeGmZYsDLmmh0-?v=1#<schluessel>
```

## Fehler

- `request to … failed`: Server nicht erreichbar. Das CLI verbindet sich nur ueber IPv4.
- `non-JSON response: …`: Es antwortet nicht der Artifact-Server, sondern etwa eine Anmeldeseite davor. Frag den User.
- In beiden Faellen: Datei ablegen und melden, nie auf claude.ai ausweichen.
