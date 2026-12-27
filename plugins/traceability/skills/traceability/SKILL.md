---
name: traceability
version: 3
description: 'Anforderung und Test beidseitig verketten: feste Kennungen in der Spec, Verweise ueber den Tests, Pruefprogramm fuer den Build. Triggers auf Kennung, Traceability, req~, impl->, "welcher Test prueft das", toter Verweis, Revision einer Anforderung, Grabstein, abgeloeste Anforderung, "Umzug offen", traceability.py, Pruefung einrichten oder erneuern.'
---

# traceability

Der Faden zwischen `specs/` und den Tests. Der Skill `spec`, falls vorhanden, sagt, **was** eine Anforderung ist; dieser sagt, **woran** man sie im Testcode wiederfindet und umgekehrt.

## Das eine Prinzip

Eine Anforderung traegt eine Kennung, die ein Mensch einmal vergibt und die danach eingefroren ist. Ein Test, der die Anforderung prueft, nennt diese Kennung. Eine Pruefung liest beide Seiten.

**Der Titel taugt nicht als Schluessel.** Er darf umformuliert werden, und zwei Anforderungen koennen denselben tragen. Alles, was an ihm haengt — auch der Merge beim Archivieren —, haengt an einem Text, den jemand verbessern darf.

**Die beiden Richtungen sind verschieden hart.** Das ist der Kern, nicht ein Detail:

| Richtung | Frage | Wirkung |
|---|---|---|
| Test → Anforderung | loest jeder Verweis auf? | **bricht den Lauf** |
| Anforderung → Test | wie viele Verweise hat sie? | **Zahl ohne Schwelle**, bricht nie |

Waeren beide hart, stuende der Lauf am ersten Tag rot und wuerde binnen Wochen umgangen. Waere keine hart, meldete ein toter Verweis nichts — genau der Zustand, gegen den der Skill gebaut ist.

**Die Ist-Spec gilt bis zum Archivieren.** Ein offenes Delta ist ein Plan: hebt es die Revision einer Anforderung oder entfernt es sie, bleibt der Verweis auf die geltende Revision gueltig (die der Ist-Spec, fehlt sie dort: die des einfuehrenden Changes) und wird nur als „Umzug offen" gezaehlt, ebenfalls ohne Tor. Erst das Archivieren macht die neue Revision zur einzigen. Einzelheiten in [`references/pruefung.md`](references/pruefung.md) unter „Offene Changes".

Dasselbe Prinzip traegt eine zweite Kette, wo sie freigeschaltet ist: Entscheidung und Datensatz, weiter unten.

## Die beiden Formate

**In der Spec**, eigene Zeile in Backticks unmittelbar unter der Ueberschrift:

```markdown
### Requirement: Ohne Anmeldung kein Zugriff
`req~access.login-required~1`

Ein Aufruf ohne gueltige Sitzung wird abgewiesen.

#### Scenario: Aufruf ohne Sitzung

- **WENN** eine geschuetzte Seite ohne Sitzung aufgerufen wird
- **DANN** wird der Aufruf abgewiesen
```

**Im Test**, Kommentar unmittelbar darueber, gleiche Schreibweise in jeder Sprache:

```go
// [impl->req~access.login-required~1]
func TestCallWithoutSessionIsRejected(t *testing.T) {
```

```ts
// [impl->req~access.login-required~1]
it('rejects a call without a session', () => {
```

Der Kommentar ist bewusst kein Testname und kein Framework-Tag: ein Name zwingt zu einer Schreibweise je Sprache, ein Tag zu einem Parser je Framework. Ein Kommentar sieht ueberall gleich aus.

**Kardinalitaet**: ein Test kann mehrere Kennungen nennen. Ein Test ohne Kennung ist erlaubt und wird nicht gemeldet — Infrastrukturtests sollen keine Anforderung tragen muessen.

## Was wann zu tun ist

| Anlass | Handgriff |
|---|---|
| Anforderung anlegen | Kurzname vergeben, Revision `1`, Backtick-Zeile setzen |
| Anforderung umformulieren, Szenarien unveraendert | nichts — die Kennung bleibt |
| Szenario ergaenzen, entfernen oder umkehren | Revision im Delta erhoehen, auch im Planning-PR; Verweise spaetestens im PR nachziehen, der archiviert |
| Change archivieren | vorher darf keine Zeile „Umzug offen" diesen Change als hebenden oder entfernenden nennen |
| Anforderung ersetzen | Nachfolger im `## REMOVED Requirements`-Block nennen |
| Anforderung verwerfen | Verweise entfernen; es bleibt kein Grabstein |
| Test schreiben, der eine Zusicherung prueft | Kommentar mit Kennung darueber |
| Test schreiben, der Infrastruktur prueft | nichts |

Die Regeln zu Kurzname, Revision und Grabstein stehen vollstaendig in [`references/kennung.md`](references/kennung.md).

## Geteilte Testsuiten

Steht ein Szenario in einer Datei, die selbst keine Testdatei ist, und wird es aus mehreren Testdateien ausgefuehrt, dann **gehoert die Kennung ueber das Szenario, nicht ueber die Aufrufstelle**. Am Aufruf stuende dieselbe Liste an jeder Stelle, die die Suite ausfuehrt — mehrfach zu pflegen und mehrfach falsch zu pflegen.

Daraus folgt, dass die Pruefung Quelldateien liest und nicht nur Testdateien. Der Preis: eine Kennung ueber einer Implementierungsfunktion zaehlt als Verweis, obwohl kein Test dahintersteht. Das laesst sich nicht maschinell unterscheiden und bleibt Konvention.

## Die zweite Kette: Datensatz und Entscheidung

Gibt es den Ordner `.docs/records/`, prueft dasselbe Werkzeug eine zweite Kette, nach demselben Muster und mit derselben Asymmetrie. Es sieht nur nach, **ob der Ordner existiert**. Den Schalter `records: true` im Frontmatter der `.docs/README.md` liest es nicht; er sagt Menschen und Agenten, dass Datensaetze auf dieser Ebene liegen sollen. Was in den Ordner gehoert, steht im Skill `docs`, falls vorhanden.

Gesucht wird `.docs/records` ab dem Ordner, aus dem das Programm aufgerufen wird, nicht ab `--spec-root`. Laeuft es woanders, gib den Ort mit, sonst entfaellt die Pruefung still. Beispiel: `--spec-root ../.docs --records-root ../.docs/records`.

**Was verkettet wird.** Ein Meeting gliedert sich in Themenbloecke mit stabiler Adresse `{KUERZEL}-{YYYY-MM-DD}-{n}`, das Kuerzel aus **2 bis 4 Grossbuchstaben**:

```markdown
### ACM-2026-08-11-2 — Freigabeprozess
```

Ein anderes Kuerzel, etwa `ACMES` mit fuenf Buchstaben, erkennt das Werkzeug nicht: der Block fehlt im Bericht, und ein `origin:` darauf bleibt ungeprueft. Das Meeting selbst braucht kein `id:`. Traegt es eines, etwa `id: ACM-2026-08-11`, darf `origin:` auch darauf zeigen.

Eine Person wird ueber ihren Dateinamen adressiert, `records/persons/max-mustermann.md` also als `max-mustermann`. Ein `id:` braucht sie nicht; ein vorhandenes gilt zusaetzlich. Beide Adressen werden einmal vergeben und danach eingefroren — aus demselben Grund wie die Kennung einer Anforderung.

Eine Entscheidung oder ein `proposal.md` nennt ihren Ausloeser im Frontmatter, ein Meeting seine Teilnehmer:

```yaml
origin: [ACM-2026-08-11-2]
participants: [max-mustermann, erika-musterfrau]
```

**Die Haerte, wie bei der ersten Kette:**

| Richtung | Frage | Wirkung |
|---|---|---|
| Entscheidung → Block · Meeting → Person | loest jeder Verweis auf? | **bricht den Lauf** |
| Block → Folgen | wie viele Changes oder abgelehnte Entscheidungen nennen ihn? | **Zahl ohne Schwelle** |

Der Grund ist derselbe: waeren beide hart, muesste jedes Gespraech eine Folge haben, bevor es abgelegt werden darf. Ein Termin, aus dem nichts folgte, ist aber ein gueltiges Ergebnis — er soll gezaehlt und nicht bestraft werden.

**Was die weiche Richtung sichtbar macht**, ist genau die Luecke, gegen die diese Kette gebaut ist: ein Gespraech, in dem etwas zugesagt wurde, und danach passierte nichts. Die Zahl beantwortet das nicht, sie stellt die Frage.

**Die zwei Felder werden verschieden gelesen, und das ist Absicht.** `participants:` enthaelt ausschliesslich Personen — dort muss **jeder** Wert aufloesen, ohne dass das Werkzeug raten muesste, was eine Person ist. `origin:` traegt dagegen Gemischtes: Dateinamen, Pfade, freie Worte wie `rekonstruiert`. Dort wird nur geprueft, was dem Themenblock-Muster entspricht — das Grossbuchstaben-Praefix macht es unverwechselbar. Alles andere laesst das Werkzeug in Ruhe, statt auf dem Altbestand rot zu stehen.

Eine Heuristik, die aus der Form eines Wertes auf seine Sorte schliesst, gab es zwischenzeitlich und ist wieder entfallen. Sie haette irgendwann falsch geraten, und ein Werkzeug, das gelegentlich falsch meldet, wird umgangen statt repariert.

**Ohne den Ordner faellt die ganze zweite Kette still weg.** Kein `records/`-Verzeichnis, keine Pruefung, keine Meldung. Ein Repo ohne diesen Zweig merkt vom Werkzeug nichts Neues.

## Wo die Pruefung laeuft

**Nicht raten.** Sie haengt am Tor, das ein Repo ohnehin hat: dem Pruefbefehl, der vor dem Merge gruen sein muss. Welcher Befehl das ist, steht in der `CLAUDE.md` des Repos unter „Bauen und Testen"; dort nachsehen, statt einen Befehl anzunehmen.

Was sie meldet und wie eine Fehlermeldung zu lesen ist: [`references/pruefung.md`](references/pruefung.md).

## Einrichten und erneuern

Das Programm laeuft im Build, und dort gibt es keine Plugins. Deshalb liegt eine committete Kopie im Repo, ueblich unter `bin/traceability/traceability.py`. Sie braucht nur Python ab 3.9, keine Pakete. Unter Windows heisst der Aufruf je nach Installation `py -3` statt `python3`.

**Einrichten**, einmal je Repo:

1. `${CLAUDE_SKILL_DIR}/scripts/traceability.py` unveraendert nach `bin/traceability/traceability.py` kopieren.
2. Beide Aufrufe an das Tor des Repos haengen:

   ```bash
   python3 bin/traceability/traceability.py --selftest
   python3 bin/traceability/traceability.py --spec-root .docs --source-root . --require-tests
   ```

   `--require-tests` nur, wenn das Repo sicher Tests hat. Vertragsszenarien ausserhalb von Testdateien kommen mit `--source <ordner>` dazu.
3. Den Befehl in der `CLAUDE.md` des Repos unter „Bauen und Testen" nennen.

**Erneuern**: Arbeitest du ohnehin in einem Repo an Spec oder Tests, vergleich die Kopie mit dem Programm im Skill:

```bash
python3 bin/traceability/traceability.py --version
python3 "${CLAUDE_SKILL_DIR}/scripts/traceability.py" --version
```

Die Ausgabe nennt Versionsnummer und Pruefsumme, etwa `traceability.py 1 0123456789ab`. Zeilenenden zaehlen nicht mit, das Ergebnis ist unter Windows, Mac und Linux gleich.

| Kopie im Repo | Was tun |
|---|---|
| gleiche Zeile | nichts |
| kleinere Nummer | erneuern, wenn sie nicht von Hand geaendert wurde |
| `unrecognized arguments: --version` | Kopie von vor der Versionsangabe: wie kleinere Nummer. Ihre Kopfzeilen `# GENERIERT`, `# source:` und `# ref-hash:` sind keine Handaenderung und fallen beim Erneuern weg |
| gleiche Nummer, andere Pruefsumme | wahrscheinlich von Hand geaendert: am `git log` pruefen |
| groessere Nummer | der Skill ist veraltet: nicht ueberschreiben, melden |

**Von Hand geaendert?** Sieh vor dem Ueberschreiben `git log -p -- bin/traceability/traceability.py` durch. Jeder Commit muss die Kopie eingerichtet oder erneuert haben. Hat einer das Programm selbst angepasst, etwa ein Testmuster ergaenzt, **ueberschreib nicht, sondern melde es** mit Commit und Aenderung. Eine Kopie mit `# ref-hash:` hilft dabei: wurde sie geaendert, bricht schon ihr `--selftest` mit „weicht von ihrer Referenz ab".

**So erneuerst du**: kopieren wie beim Einrichten, als **eigener Commit im laufenden PR**, danach die Pruefung laufen lassen und die Erneuerung im PR nennen, mit alter und neuer Version. Mach **keinen eigenen PR nur dafuer**.

## Antipattern

- **Kennung aus dem Titel ableiten.** Dann haengt sie wieder an einem Text, der sich aendern darf — und wird bei langen Titeln unlesbar lang.
- **Fortlaufende Nummer ohne Namen.** Driftet nie und sagt an der Stelle nichts, an der sie gelesen wird: im Testkommentar.
- **Alte Kennung auf die neue umleiten.** Haelt den Lauf gruen und verschweigt, dass der Test eine Zusicherung prueft, die es nicht mehr gibt. Ein sichtbarer Bruch ist der Zweck, kein Unfall.
- **Die Zahl aus Richtung 2 als Abdeckung lesen.** Sie zaehlt Verweise. Ob ein Test seine Anforderung wirklich prueft, entscheidet ein Mensch.
- **Kennung ueber jede Funktion schreiben.** Ein Anker in Implementierungscode kostet Aufwand ohne die Zusicherung, die ein Test gibt.
- **Revision erhoehen, weil sich der Text geaendert hat.** Gemessen wird an den Szenarien, nicht an der Prosa.
- **Revision im Delta zuruecksetzen, damit der Lauf gruen wird.** Ein offenes Delta bricht den Lauf nicht mehr; wer die Revision zurueckdreht, loescht nur die Information, dass die Zusicherung sich aendert.
