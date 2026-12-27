# Die Pruefung — was bricht, was zaehlt, wie man sie liest

## Was sie tut

Sie sammelt die Kennungen aus den Anforderungen ein — aus der Ist-Spec und aus den Delta-Specs laufender Changes —, sammelt die Verweise aus den Quelldateien ein und stellt beide Mengen gegenueber. Ein offenes Delta ersetzt die Ist-Spec dabei nicht, sondern tritt neben sie (Abschnitt „Offene Changes").

Sie ist ein Werkzeug der Werkbank, kein Teil des Produkts. Sie gehoert deshalb **nicht** in das Konfigurationsverzeichnis eines Agenten und nicht in den Anwendungscode.

## Wo sie laeuft

Am Tor, das das Repo ohnehin hat: dem Pruefbefehl, der vor dem Merge gruen sein muss. **Welcher Befehl das ist, steht in der `CLAUDE.md` des Repos**; nicht raten und keinen zweiten Weg daneben bauen.

Kein eigener Hook: ein Pre-commit-Hook laeuft ausserhalb des Containers und laesst sich mit `--no-verify` uebergehen. Kein eigener Workflow: ein zusaetzlicher Lauf kostet Kontingent, ohne etwas zu pruefen, das das vorhandene Tor nicht auch prueft.

## Die beiden Richtungen

**Richtung 1 — jeder Verweis loest auf. Bricht den Lauf.**

| Fall | Wirkung | Meldung |
|---|---|---|
| Verweis auf die Revision der Ist-Spec, kein offenes Delta hebt sie | loest auf | — |
| Verweis auf die Revision der Ist-Spec, ein offenes Delta traegt eine hoehere | loest auf, **Umzug offen** | Anforderung und Change |
| Anforderung fehlt in der Ist-Spec: Verweis auf die Revision des einfuehrenden Changes (niedrigste offene), ein anderer offener Change traegt eine hoehere | loest auf, **Umzug offen** | Anforderung, einfuehrender und hebender Change |
| Verweis auf die hoechste Revision ueber Ist-Spec und alle offenen Deltas | loest auf | — |
| Verweis auf eine Anforderung, die ein offenes Delta entfernt (das REMOVED nennt die geltende Revision oder eine hoehere; ein REMOVED auf einer aelteren Revision ist liegengeblieben und zieht nichts um) | loest auf, **Umzug offen** | Anforderung, Change, Nachfolger |
| Kennung existiert nirgends | **bricht** | Datei, Zeile, nicht aufloesbare Kennung |
| Verweis auf jede andere Revision, aelter oder neuer, auch eine Zwischenrevision zweier offener Changes | **bricht** | zusaetzlich die vorgefundene Revision; bei offenem Umzug geltende Revision und alle Umzuege |
| Anforderung abgeloest (archiviert, Grabstein) | **bricht** | zusaetzlich die Kennung des Nachfolgers; ein Grabstein in der Ist-Spec gilt auch dann, wenn ein offenes Delta den Kurznamen noch definiert — das Delta belebt ihn nicht wieder |
| Anforderung verworfen (archiviert) | **bricht** | ohne Nachfolger |
| Kurzname doppelt vergeben | **bricht** | beide Fundstellen |

**Richtung 2 — Verweise je Anforderung. Bricht nie.**

Eine Zahl ohne Schwelle. `0` neben einer Anforderung ist eine Aussage und kein Fehler. Verweise mit „Umzug offen" stecken **nicht** in dieser Zahl; eine Anforderung, die nur solche hat, zaehlt als „ohne Verweis" — kein Test zeigt auf die Ziel-Revision, die alten Verweise stehen unter „Umzug offen".

## Offene Changes — die Ist-Spec gilt bis zum Archivieren

Ein offenes Delta unter `changes/*/specs/` ist ein **Plan**, kein neuer Ist-Stand. Bis der Change archiviert ist, tut der Code das, was die Ist-Spec sagt, und ein Test, der genau das prueft, ist nicht falsch. Deshalb gelten waehrend dieser Zeit **zwei** Revisionen einer Anforderung: die **geltende** und die hoechste ueber Ist-Spec und alle offenen Deltas.

Geltend ist die Revision der Ist-Spec. **Steht die Anforderung dort gar nicht**, gilt die des Changes, der sie eingefuehrt hat — die niedrigste unter den offenen Deltas. Ein ADDED-Change ist oft umgesetzt, bevor er archiviert wird; seine Revision erfuellt der Code dann schon. Beispiel aus `acme/shop`: `req~article-import.preview~1` kam per ADDED aus `2026-08-11-article-import` (umgesetzt, nie archiviert), `2026-09-02-preview-filter` hob auf `~2`. Die Tests auf `~1` bleiben gruen, mit der Herkunft `offen in 2026-08-11-article-import`.

Ein Umzug ist nur offen, wenn ein offener Change **ueber** den geltenden Stand hebt oder die Anforderung entfernt. Ein Delta auf derselben oder einer niedrigeren Revision zieht nichts um und drueckt den Stand auch nicht herunter.

Beispiel: Die Ist-Spec traegt `req~article-import.csv-import~3`, ein Planning-PR hebt sie im Delta auf `~4`. Danach

- bleibt `[impl->req~article-import.csv-import~3]` gruen und erscheint im Bericht als **Umzug offen**, mit dem Namen des Changes;
- ist `[impl->req~article-import.csv-import~4]` schon gueltig — ein Test darf vorweg geschrieben werden;
- bricht `~2` oder `~5` wie jede andere falsche Revision.

Heben zwei offene Changes nacheinander an (`~3` → `~4` → `~5`), loesen `~3` und `~5` auf; `~4` ist weder geltend noch Ziel und bricht. Die Meldung nennt dann den geltenden Stand und alle offenen Umzuege:

```
Verweis auf req~x~4, geltend ist ~3, offen: A hebt auf ~4; B hebt auf ~5
```

Dasselbe gilt fuer eine Anforderung, die ein offenes Delta unter `## REMOVED Requirements` fuehrt: der alte Verweis zaehlt als Umzug offen, bis archiviert ist, und bricht danach als abgeloest bzw. verworfen.

**So steht es im Bericht.** Unter der Anforderung eine Zeile je offenem Umzug, mit der Zahl der Verweise auf die geltende Revision, deren Herkunft und dem haltenden Change:

```
Umzug offen: {n} Verweis(e) auf ~{rev} ({Ist-Spec | offen in <change>}) — <change> hebt auf ~{rev}
Umzug offen: {n} Verweis(e) auf ~{rev} (…) — <change> entfernt sie, Nachfolger req~x~n
Umzug offen: {n} Verweis(e) auf ~{rev} (…) — <change> entfernt sie, ohne Nachfolger
```

Mehrere Umzuege stehen mit `; ` getrennt hinter dem Strich. Beispiel:

```
Umzug offen: 6 Verweis(e) auf ~3 (Ist-Spec) — 2026-09-02-preview-filter hebt auf ~4
```

Unter der Zeile mit den Gesamtzahlen folgt dann:

```
{N} Verweis(e) mit Umzug offen bei {M} Anforderung(en) — bricht nicht, gilt bis zum Archivieren des Changes.
```

**Das Archivieren ist der Schalter.** Erst dann gilt nur noch die neue Revision, und jeder Verweis auf die alte bricht. Deshalb darf vor dem Archivieren keine Zeile „Umzug offen" mehr den Change als hebenden oder entfernenden nennen (`<change> hebt auf …`, `<change> entfernt sie …`): die Tests ziehen im selben PR um, der archiviert — im Normalfall der Umsetzungs-PR. Als blosse Herkunft (`offen in <change>`) darf er stehen bleiben; nach dem Archivieren wird daraus `Ist-Spec`. Den Schritt fuehrt der Skill `spec` in seiner Archiv-Phase.

**Umzug offen ist weich, wie Richtung 2.** Der Bericht zeigt die Zahl je Anforderung mit dem Namen des Changes; sie haelt nichts an. Ein Change, der nie archiviert wird, haelt die alte Revision unbegrenzt gueltig — das ist eine sichtbare Luecke, kein Fehler, denn der Code tut ja weiter das Alte. Ein Tor an dieser Stelle wuerde wieder den Zustand erzeugen, gegen den die Regel gebaut ist: ein Planning-PR legt das Release-Tor lahm, bis die Umsetzung fertig ist.

Warum so und nicht anders: Planning-PRs haben das Release-Tor mehrfach rot gesetzt, einmal knapp sechs Stunden lang. Verworfen wurden dabei:

| Alternative | Warum nicht |
|---|---|
| Statusfeld im `proposal.md`, das die Pruefung liest | Muss von Hand umgestellt werden und wird vergessen. Das Archivieren findet ohnehin statt. |
| Delta erst im Umsetzungs-PR | Der Planning-PR soll gerade festhalten, welche Zusicherung sich wie aendert. |
| Revision im Delta zuruecksetzen | Das Delta behauptet dann, die Zusicherung bleibe gleich. |
| Tor bis zur Umsetzung rot lassen | Ein Tor, das regelmaessig grundlos rot steht, wird umgangen. |

Der Bericht sagt **verkettet** und **Verweise**. Er sagt nicht **abgedeckt** — die Wortwahl ist keine Kosmetik: sobald die Zahl als Abdeckung gelesen wird, wird sie zur Quote, und dann wird sie erfuellt statt benutzt.

## Warum nicht beide hart

Weil beide hart am ersten Tag rot stuende. Der dokumentierte Fehlschlagsmodus solcher Ketten ist nicht, dass sie zu schwach sind, sondern dass sie binnen Wochen aufgegeben werden — durch eine Dauerausnahme, die niemand mehr zurueckdreht.

Eine Zahl ohne Tor erzeugt diese Ausnahme gar nicht erst. Sie macht die Luecke sichtbar, ohne die Arbeit anzuhalten.

## Die Kopie im Repo

Die Pruefung wird einmal geschrieben, im Skill, und liegt als committete Kopie in jedem Repo. Einrichten, Vergleichen und Erneuern stehen in [`../SKILL.md`](../SKILL.md) unter „Einrichten und erneuern". **Aendere die Kopie nie von Hand.** Fehlt ihr etwas, gehoert die Aenderung in das Programm im Skill, danach wird die Kopie erneuert.

**Warum strenger als bei einem kopierten Dokument**: eine abgewichene Textkopie ist ein Textunterschied. Eine abgewichene Pruefung heisst, dass zwei Repos verschieden streng pruefen — und eine Zusicherung, deren Haelften sich uneinig sein koennen, sichert nichts zu.

Dazu traegt die Kopie ihre eigenen Testfaelle, die das Tor mit `--selftest` vor der eigentlichen Pruefung laufen laesst.

## Eine Meldung lesen

Der erste Blick geht auf die **Art** des Fehlers, nicht auf die Datei:

- **Nicht aufloesbar** — die Anforderung existiert nicht (mehr). Entweder der Verweis ist alt, oder die Kennung wurde falsch getippt.
- **Revision** — Anforderung und Test sind sich ueber den Stand uneinig: der Verweis trifft weder die geltende Revision noch die hoechste ueber Ist-Spec und offene Deltas. Erst die Anforderung lesen, dann entscheiden, ob der Test noch das Richtige prueft. **Nicht** die Zahl im Kommentar hochsetzen, bis es gruen ist.
- **Umzug offen** — kein Fehler, sondern eine Ankuendigung: ein offener Change hebt oder entfernt die Anforderung, der Test zeigt noch auf die geltende Revision. Nichts tun, solange der Change nicht umgesetzt ist; beim Archivieren des genannten Changes zieht der Test um. Steht eine Zahl hier ueber Wochen still, ist der Change liegengeblieben — eine Frage an den Change, nicht an den Test.
- **Abgeloest** — die Meldung nennt das Ziel. Der Test zieht um, nachdem jemand geprueft hat, dass er die neue Zusicherung ueberhaupt prueft.
- **Doppelter Kurzname** — zwei Anforderungen streiten um einen Namen. Eine bekommt einen neuen; welche, entscheidet, wer weniger Verweise hat.
- **Kopie weicht von ihrer Referenz ab** — kommt nur aus einer alten Kopie mit `# ref-hash:`: jemand hat die Kopie editiert statt der Quelle. Nicht ueberschreiben, sondern melden, siehe „Einrichten und erneuern" in [`../SKILL.md`](../SKILL.md).

## Was sie nicht tut

- Sie beurteilt nicht, **ob** ein Test seine Anforderung wirklich prueft. Das ist die `verify`-Phase und bleibt menschlich.
- Sie erzeugt keine Anforderungen aus Tests. Die Spec ist die Vorgabe, nicht das Protokoll.
- Sie meldet keinen Test ohne Kennung.
- Sie unterscheidet nicht, ob eine Kennung ueber einem Szenario oder ueber einer Implementierungsfunktion steht. Beides zaehlt als Verweis; dass nur das erste gemeint ist, bleibt Konvention.
