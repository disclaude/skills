---
name: runner-check
version: 1
description: 'Plattenplatz dieses Rechners pruefen: wie voll, was am schnellsten waechst, welche Reste beendeter Sessions herumliegen (Scratchpads, Docker, Caches, Transkripte). Berichtet nur, loescht nichts. Triggers auf Platte voll, kein Speicherplatz, "no space left on device", was belegt den Platz, Scratchpads aufraeumen, Docker belegt zu viel, runner-check WARNUNG.'
---

# runner-check

Beim Start einer Session meldet ein Hook den freien Platz und die letzten gemessenen Posten. Dieser Skill liefert den
vollen Bericht. **Er berichtet nur:** Das Skript schreibt allein in seinen Cache-Ordner `~/.cache/runner-check`.

## Wann

| Bedingung | Befehl |
|---|---|
| Hook meldet `WARNUNG`, oder der User fragt nach dem Platz | `bash "${CLAUDE_SKILL_DIR}/scripts/runner-check.sh" report` |
| Stand fehlt oder ist zu alt, vor einer Entscheidung ueber das Loeschen | dasselbe mit `report --fresh` |

`--fresh` misst und wartet darauf, je nach Rechner Sekunden bis viele Minuten: im Hintergrund starten.

## Nach einer Warnung

- Sag dem User in der ersten Antwort, wie voll die Platte ist, und nenne die groessten Posten. Beispiel: „Noch 38 GB
  frei (92 % belegt). Groesste Posten: Docker-Images 117 GB, Transkripte 8 GB."
- **Loesche, stoppe oder raeume nichts auf ohne sein ausdrueckliches Ja zu genau diesem Posten.** Ein Ja zu den
  Docker-Images gilt nicht fuer die Volumes.

## Bericht lesen

- **Veraenderung** vergleicht mit der juengsten Messung, die mindestens 1 h alt ist, sonst mit der aeltesten. Erst ab
  1 h Abstand rechnet das Skript hoch, wann die Platte voll ist.
- **„nicht gemessen"** heisst unbekannt, nicht 0. Der Posten kann der groesste sein.
- **„mindestens"**: Ein Teil war nicht lesbar.
- **„liegt auf einem anderen Dateisystem"**: Loeschen schafft dort keinen Platz auf der gemeldeten Platte.
- **„nicht zu dieser Platte gezaehlt"**: Der Ort ist unbekannt, etwa bei einem Docker-Host im Netzwerk oder einem
  Laufwerk, das nicht antwortet. Ob Loeschen hier Platz schafft, ist offen.
- **„laut Docker unbenutzt"** heisst nur: kein Container benutzt es. In einem Volume koennen trotzdem Daten liegen, die
  es sonst nirgends gibt.
- Posten ueberschneiden sich, zaehle sie nicht zusammen. Beispiel: Docker-Images teilen sich Schichten.
- **„Nicht zugeordnet"** ist belegter Platz, den kein Posten erklaert, ab 10 % der belegten Menge. Es ist eine
  Schaetzung. Gemessen werden nur bekannte Orte, andere Benutzerkonten fehlen. Ist der Rest gross, frag den User nach
  weiteren Ordnern und trag sie in `RUNNER_CHECK_EXTRA_DIRS` ein.
- Einheiten sind dezimal wie bei Docker (1 GB = 1000 MB). `df -h` zeigt kleinere Zahlen.
- Belegt ist alles, was nicht frei ist, auch die Reserve des Systems. `df` zeigt deshalb bis zu 5 Punkte weniger.

| Scratchpads | Bedeutung |
|---|---|
| von laufenden Sessions benutzt oder genannt | nicht anfassen |
| beendeter Sessions | Das Transkript der Session belegt, dass der Ordner ihr gehoert, und sie laeuft nicht mehr |
| Session unklar | nicht anfassen. Kein Besitzer gefunden, oder es ist nicht sicher, ob die Session noch laeuft |

Der Bericht nennt bei beendeten Sessions nur die Ordnernummer. Schreib den vollen Pfad nicht ohne Grund aus: Er steht
dann im Transkript deiner Session, und der Ordner gilt als benutzt, solange sie laeuft.

## Einstellungen

Im `env`-Block einer `settings.json`. In `~/.claude/settings.json` gelten sie fuer den ganzen Rechner:

```json
{
  "env": {
    "RUNNER_CHECK_LIMIT_PERCENT": "85",
    "RUNNER_CHECK_EXTRA_DIRS": "~/acme/shop/target;/srv/acme"
  }
}
```

| Variable | Vorgabe | Bedeutung |
|---|---|---|
| `RUNNER_CHECK_LIMIT_PERCENT` | `80` | Ab so viel Prozent belegt kommt die Warnung |
| `RUNNER_CHECK_MAX_AGE_MINUTES` | `60` | Ab diesem Alter misst der Hook die Posten im Hintergrund neu |
| `RUNNER_CHECK_TIMEOUT_SECONDS` | `180` | Zeitgrenze je Posten |
| `RUNNER_CHECK_EXTRA_DIRS` | – | Weitere Ordner, mit `;` getrennt |
| `RUNNER_CHECK_EXCLUDE` | – | Globs auf ganze Pfade, mit `;` getrennt, etwa `*/.gradle/*`. `docker` laesst Docker aus |
| `RUNNER_CHECK_CONFIG_DIRS` | – | Weitere Config-Ordner von Claude Code. `~/.claude`, `~/.claude-*` und `$CLAUDE_CONFIG_DIR` findet das Skript selbst |

- Eine Ausnahme nimmt einen ganzen Posten heraus, keinen Teil eines Ordners.
- Bei einem ungueltigen Wert gilt die Vorgabe, und der Bericht sagt es.
- Unter Windows gelten Pfade in der Form von Git Bash: `/c/acme/shop`.
