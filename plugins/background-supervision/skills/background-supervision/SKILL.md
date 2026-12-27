---
name: background-supervision
version: 1
description: 'Laufende Hintergrundarbeit beaufsichtigen: Laeufe (Build, Render, CI, Deploy) und Sub-Agents ueber 15 Minuten alle 15 Minuten am Fortschritt pruefen und eingreifen, wenn etwas haengt oder sich im Kreis dreht. Nicht fuer die Live-Aufsicht eines Pull Requests. Triggers auf langer Lauf, Lauf ueber Nacht, "haengt der Lauf", "warte auf den Lauf", run_in_background, Monitor, CronCreate, Sub-Agent haengt.'
---

# background-supervision

Claude Code meldet selbst, wenn ein Hintergrundlauf oder Sub-Agent **fertig** ist. Es meldet nicht, wenn etwas
**haengt** oder sich im Kreis dreht. Dafuer ist dieser Skill. Die Hauptsession prueft selbst, auch Laeufe, die ein
Sub-Agent gestartet hat.

Die Schemas der genannten Werkzeuge muessen evtl. erst nachgeladen werden.

## Wann

| Erwartete Dauer | Beim Start |
|---|---|
| hoechstens 15 Minuten | nichts |
| unklar | ein einmaliger Weckruf nach 15 Minuten |
| laenger | Pruefung alle 15 Minuten |

- Laeuft beim Weckruf noch etwas, beginnt die Pruefung alle 15 Minuten.
- Weckruf: `CronCreate`, einmalig. Ohne dieses Werkzeug `sleep 900` als Hintergrundbefehl, sein Ende weckt dich.
- Pruefung: ein wiederkehrender `CronCreate`-Job fuer alle Laeufe und Agents zusammen, etwa `7,22,37,52 * * * *`.
  Laeuft nichts mehr, loesch ihn mit `CronDelete`.
- `Monitor` meldet einzelne Ereignisse, etwa Fehlerzeilen im Log. Er ersetzt die Pruefung nicht.

## Fortschritt messen

1. **Miss den Fortschritt, nicht den Prozess.** Es zaehlen neue Ausgabe, neue Dateien, ein neuer Status.
2. **Miss dort, wo das Werkzeug gerade schreibt.** Beispiel: Ein Render schreibt seine Bilder im Container und kopiert
   sie erst am Ende. Zaehl im Container, der Zielordner bleibt bis zum Schluss leer.
3. **Lies vom Protokoll eines Sub-Agents nur Aenderungszeit und letzte Eintraege, nie das ganze.** Den Pfad nennt das
   Agent-Werkzeug beim Start. Welche Agents laufen, zeigt `ListAgents`.
4. **Wartet ein Agent auf einen eigenen Lauf, miss diesen Lauf.** Das Protokoll steht dann zu Recht still.

Gleich auf Mac, Linux und in Git Bash, `F` ist das Protokoll oder die Log-Datei:

```bash
F="/pfad/aus/dem/start-ergebnis"
find -L "$F" -mmin +15                       # nennt die Datei nur, wenn sie 15 Minuten still steht
tail -n 5 "$F" | LC_ALL=C cut -c 1-600       # letzte Eintraege, gekuerzt
```

## Verschwendung erkennen

- derselbe Befehl oder dieselbe Datei mehrmals, ohne Aenderung dazwischen
- die volle Testsuite oefter als einmal am Ende und einmal je Korrektur
- CI angestossen, obwohl der Auftrag es verbietet

## Reagieren

| Befund | Reaktion |
|---|---|
| alles in Ordnung | hoechstens eine Zeile |
| lebendig, aber ineffizient | Korrektur mit `SendMessage`, dem User melden |
| 15 Minuten ohne Fortschritt | mit `TaskStop` beenden, Ursache suchen, hoechstens einmal neu starten, dem User melden |

Sieh vor dem Neustart nach, was schon geaendert ist und was noch laeuft. Der neue Auftrag setzt dort an.

Beispiel: Ein Sub-Agent behebt einen Fehler in `acme/shop`. Die Pruefung sieht dreimal denselben Testlauf ohne
Aenderung am Code. Er bekommt: „Starte die Tests nicht noch einmal. Behebe erst den Fehler aus dem letzten Lauf.“
