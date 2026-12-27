# Die Kennung — vergeben, eingefroren, revisioniert

## Aufbau

```
req~{capability}.{kurzname}~{revision}
```

- **`capability`** ist der Ordnername unter `specs/`. Er macht den Namen eindeutig: derselbe Titel kann in zwei Faehigkeiten stehen und zwei verschiedene Anforderungen meinen.
- **`kurzname`** wird von einem Menschen vergeben, kebab-case, sprechend, **und englisch**. Er beschreibt die Zusicherung, nicht die Ueberschrift.
- **`revision`** beginnt bei `1` und steigt nur nach der Regel unten.

Die Form stammt von OpenFastTrace. Uebernommen ist die Grammatik, nicht das Programm — damit bleibt der Rueckfall auf ein fertiges Werkzeug offen, ohne heute eines betreiben zu muessen.

## Der Kurzname ist englisch, auch auf einer deutschen Ebene

Die Kennung ist eine **Adresse**, die ein Werkzeug liest — damit gehoert sie zur Struktur, und die
haengt nicht an der Inhaltssprache einer Ebene. `lang:` entscheidet ueber Fliesstext, nicht ueber
Bezeichner. Derselbe Grund, aus dem Ordnernamen, Dateinamen und Frontmatter-Schluessel englisch
sind: was ein Merge, ein Grep oder ein Parser liest, darf nicht von einer Einstellung abhaengen.

**Warum das hier steht**: ohne diese Regel folgt der Kurzname der Inhaltssprache. Bei `lang: de`
sind so einmal 230 Kennungen mit deutschen Kurznamen entstanden. Sie mussten umbenannt werden, samt
der Testkommentare, die auf sie zeigten.

Eine Umbenennung ist erlaubt, solange sie **beide** Seiten der Kette in einem Commit bewegt und die
Pruefung danach dieselben Zahlen zeigt. Sie bleibt trotzdem Nacharbeit — die Einfrier-Regel unten
schuetzt vor Drift ueber Monate, nicht vor der Korrektur des ersten Tages.

## Vergeben, nicht abgeleitet

Der Kurzname wird beim Anlegen der Anforderung **gesetzt** und danach nicht mehr geaendert. Das ist der ganze Punkt: der Titel darf umformuliert werden, ohne dass ein Verweis reisst.

Zwei naheliegende Alternativen und warum sie nicht taugen:

| Alternative | Warum nicht |
|---|---|
| Aus dem Titel erzeugter Slug | Bindet die Kennung an einen Text, der sich aendern darf. Lange Titel ergeben unlesbare Kennungen in jedem Testkommentar. |
| Fortlaufende Nummer je Faehigkeit | Driftet nie, sagt aber nichts an der Stelle, an der sie gelesen wird. `req~access.7~1` zwingt zum Nachschlagen. |

**Sprechend und stabil sind beim abgeleiteten Namen nicht gleichzeitig zu haben.** Deshalb der Handgriff: einmal denken, dann eingefroren.

**Eindeutigkeit ist pruefbeduerftig.** Was vergeben statt errechnet wird, kann doppelt vergeben werden. Zwei gleiche Kurznamen in einer Faehigkeit sind ein Fehler und brechen den Lauf.

## Wann die Revision steigt

**Nur, wenn die Zusicherung bricht — gemessen an den Szenarien, nicht an der Prosa.**

| Aenderung | Revision |
|---|---|
| Titel umformuliert | bleibt |
| Fliesstext praezisiert, gekuerzt, korrigiert | bleibt |
| Szenario sprachlich umformuliert, Zusicherung nachweislich unveraendert | bleibt, wenn die Aenderung das rechtfertigt |
| `WENN`/`DANN`/`UND`-Zeile ergaenzt | **steigt** |
| `WENN`/`DANN`/`UND`-Zeile entfernt | **steigt** |
| Bedingung oder Ergebnis umgekehrt | **steigt** |
| Szenario hinzugefuegt oder entfernt | **steigt** |

Im Zweifel gilt die Frage: **koennte ein Test, der die alte Fassung erfuellt, die neue verletzen?** Ja → steigt.

Steigt die Revision, sind die Verweise nachzuziehen. Das ist Absicht: jeder Test, der auf die Anforderung zeigt, wird dabei einmal angesehen.

**Die Revision steigt im Delta, schon im Planning-PR.** Ein Change, der eine Zusicherung bricht, traegt die endgueltige Revision unter `## MODIFIED Requirements` von Anfang an — auch wenn der Code dazu erst in einem spaeteren PR entsteht. Beispiel: das Delta hebt `req~article-import.csv-import~3` auf `~4`, waehrend die Ist-Spec und alle Tests noch `~3` tragen.

**Nachgezogen wird beim Archivieren, nicht beim Planen.** Bis der Change archiviert ist, bleibt die Revision der Ist-Spec gueltig; ein Verweis darauf zaehlt nur als „Umzug offen". Der Verweis auf die neue Revision gilt ebenfalls schon, ein Test darf also vorweg umziehen. Spaetestens im PR, der archiviert, zeigen alle Verweise auf die neue Revision. Eine Revision im Delta zurueckzudrehen, damit ein Lauf gruen wird, ist kein Ausweg — es loescht die Information, dass die Zusicherung bricht. Die Mechanik steht in [`pruefung.md`](pruefung.md) unter „Offene Changes".

## Revisionsfehler brechen

Als Revisionsfehler gilt jeder Verweis, der **weder** die geltende Revision (die der Ist-Spec, fehlt sie dort: die des einfuehrenden offenen Changes) **noch** die hoechste ueber Ist-Spec und offene Deltas trifft — auch eine Zwischenrevision zweier offener Changes:

- **Verweis auf eine aeltere Revision** — der Test kennt die Anforderung noch in einer Fassung, die schon archiviert abgeloest ist. Er wurde nicht nachgezogen.
- **Verweis auf eine neuere Revision** — keine Spec und kein offenes Delta traegt sie. Die Anforderung wurde zurueckgenommen oder der Verweis vertippt.

Beide brechen den Lauf. Der zweite Fall sieht harmlos aus und ist es nicht: er heisst, dass Test und Spec sich ueber den Stand uneinig sind.

## Abgeloest und verworfen

**Abgeloest** — die Anforderung wird durch eine andere ersetzt. Der `## REMOVED Requirements`-Block nennt den Nachfolger:

```markdown
## REMOVED Requirements

### Requirement: Ohne Anmeldung kein Zugriff
`req~access.login-required~1`

Reason: ersetzt durch die feinere Rechtepruefung.
Superseded by: `req~access.role-decides~1`
```

Im Delta heisst die Ueberschrift `### Requirement:`. Mit `### Superseded:` erkennt die Pruefung dort keinen Umzug: sie zaehlt alte Verweise als normale Verweise, bis der Change archiviert ist.

Beim Archivieren wird daraus in der Ist-Spec ein **Grabstein** mit `### Superseded:`, ohne `Reason:`:

```markdown
### Superseded: Ohne Anmeldung kein Zugriff
`req~access.login-required~1`
Superseded by: `req~access.role-decides~1`
```

Der Grabstein traegt **zwei** Kennungen: die eigene direkt unter der Ueberschrift, damit ein alter Verweis ihn ueberhaupt trifft, und die des Nachfolgers hinter `Superseded by:`. Fehlt die erste, laeuft der Verweis ins Leere statt in die Umzugsmeldung — die Pruefung kann den Grabstein dann keiner Kennung zuordnen.

Der Grabstein macht den alten Verweis **nicht** wieder gueltig — er traegt nur das Ziel in die Fehlermeldung. Ein Test, der auf die abgeloeste Kennung zeigt, bricht den Lauf und erfaehrt dabei, wohin er umziehen soll.

**Verworfen** — die Anforderung faellt ersatzlos weg. Es bleibt kein Grabstein, der Verweis loest gegen nichts auf, die Meldung nennt keinen Nachfolger.

**Warum nicht weiterleiten.** Eine Umleitung von der alten auf die neue Kennung haelt den Lauf gruen. Genau das ist der Fehler: der Test prueft dann eine Zusicherung, die es nicht mehr gibt, und niemand sieht es. Ein stiller Bruch mit einem gruenen Haken davor ist schlechter als ein lauter.

## Ueber die Change-Grenze

Eine Anforderung entsteht als Delta in einem Change und wandert beim Archivieren in die Ist-Spec. **Die Kennung wandert unveraendert mit** — sie wird im Delta vergeben, nicht erst beim Archivieren.

Aufgeloest wird deshalb gegen die Ist-Spec **und** gegen die Delta-Specs laufender Changes. Ein Test darf auf eine Anforderung zeigen, die noch in keinem Archiv steht. Umgekehrt setzt ein offenes Delta die Ist-Spec nicht ausser Kraft: was dort gilt, gilt bis zum Archivieren weiter (Abschnitt „Wann die Revision steigt").

Das repariert nebenbei den Merge: er suchte die Anforderung bisher ueber exakte Titelgleichheit und brach ab, wenn er sie nicht fand. Mit der Kennung haengt er nicht mehr an einem Text.
