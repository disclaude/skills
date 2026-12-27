---
name: claude-md-review
version: 1
description: 'Eine CLAUDE.md auf jeder Ebene kurz halten und belegen, dass keine Regel verloren ging: Groessengrenze, Befehle statt Fliesstext, Begruendung und Stand auslagern, Verlustpruefung, Fragenkatalog alt gegen neu. Pflicht nach jeder Aenderung an einer CLAUDE.md. Triggers auf CLAUDE.md geaendert, pruefen, kuerzen, aufraeumen, "zu viele Tokens beim Start", Fragenkatalog, ask.py, check.py.'
---

# claude-md-review

Eine CLAUDE.md wird befolgt, nicht gelesen. Jedes Zeichen darin laedt in jeder Session dieser Ebene und in jedem
Sub-Agent, der dort arbeitet. Hinein gehoert nur, was vor Arbeitsbeginn sitzen muss. Alle Beispiele stammen aus dem
erfundenen Repo `acme/shop`.

## Schreibregel

- Imperativ, Stichpunkte, Tabellen. Kein Fliesstext, keine Einleitungssaetze.
- Ein Thema je Zeile: Zusammengehoeriges in kurzen Hauptsaetzen, hoechstens 300 Zeichen. Ein Wort je Begriff, keine
  Synonyme, keine Fuellwoerter. Beispiel: "`.env`: nie lesen, nie bearbeiten. Nur der User aendert sie."
- Kein Warum. Datum, Anlass, PR-Nummer, Zitat, Begruendung → Decision.
- Ein Halbsatz Warum nur, wenn sonst ein Grenzfall falsch entschieden wird. Beispiel: "Wortlaut vor dem Versand
  bestaetigen lassen (geht nach aussen)". So ist klar, dass eine interne Notiz keine Bestaetigung braucht.
- `→ <pfad>` nur, wo das Nachlesen einen Grenzfall entscheidet, nicht an jeder Regel.
- Je Regel hoechstens ein Beispiel, als Code oder Halbsatz. Verneinungen woertlich.
- Tabellen mit Entscheidung oder Bedingung bleiben. Spalten zum Grund fallen weg.
- Skill-Ausloeser als Tabelle *Bedingung · Skill*, nicht als Fliesstext je Skill.
- Steht die Regel schon in einem Skill oder anderen Abschnitt: verweisen, nicht wiederholen. Je Thema eine Stelle.
- Muss nicht in jeder Session dieser Ebene sitzen → Skill.
- Uebergangszustaende → Karte oder Plan.

## Wann

- **Nach jeder Aenderung an einer CLAUDE.md**, auf jeder Ebene, auch nach einer einzigen Zeile.
- Auf Anfrage: "pruef die CLAUDE.md", "zu viel Text", "kuerz das".

Der Hook dieses Plugins meldet sich nach jedem `Edit` oder `Write` auf eine `CLAUDE.md` mit dem Ergebnis von
`check.py`. Die Meldung ist der Ausloeser, nicht die Pruefung: Der Skill laeuft trotzdem ganz. Der Hook gilt nur in
Repos, die das Plugin einschalten, und schweigt ohne Python 3. Die Pflicht gilt auch ohne Meldung.

| Umfang | Schritte |
|---|---|
| Klein: eine Regel dazu, umformuliert oder verschoben | 1, 2, 7, 8, nach Kuerzung 6. Betroffene Fragen (`--nur`) |
| Gross: Bereinigung einer ganzen Datei | alle, ganzer Katalog |

## Ablauf

1. **Mechanik.** `python3 "${CLAUDE_SKILL_DIR}/scripts/check.py" <datei> [<datei> …]`. Exit 1 heisst: Fehler offen.
   Warnungen sind Hinweise fuer Schritt 3, keine Freigabe zum Ignorieren. Ebenen, Grenzen und Optionen:
   [`references/check.md`](references/check.md).
2. **Katalog und Lauf alt.** Fehlt der Katalog der Ebene, leite ihn ab. Sichere die alte Fassung und lass sie laufen:
   `python3 "${CLAUDE_SKILL_DIR}/scripts/ask.py" --claude-md <alt> --katalog <katalog> --out <antworten>`.
   Steht der Edit schon, kommt die alte Fassung aus Git. Der Lauf alt geht trotzdem vor jedem weiteren Schritt.
   Format, Ableitung und Lauf: [`references/question-catalog.md`](references/question-catalog.md).
3. **Urteil.** Ordne jeden Abschnitt ein, Ergebnis ist die Tabelle unter "Befund-Format". Bei mehr als einer Datei oder
   einer Datei ueber der Grenze: ein `opus`-Sub-Agent, der diesen Skill per Pfad liest und die Datei samt allen
   hoeheren CLAUDE.md bekommt. Dopplungen sieht nur, wer die Hierarchie kennt.
4. **Vorlegen.** Bei einer Bereinigung geht die Tabelle an den User, bevor etwas verschoben oder gestrichen wird. Bei
   einer kleinen Aenderung nicht.
5. **Umsetzen.** Erst die Ziele schreiben (Spec, Decision, Skill), dann die CLAUDE.md kuerzen. Nie umgekehrt.
6. **Verlustpruefung.** Pflicht, sobald etwas gestrichen oder umformuliert wurde:
   [`references/loss-check.md`](references/loss-check.md).
7. **Lauf neu und Auswertung.** Neue Fassung gegen denselben Katalog, dann alt gegen neu vergleichen. Klaere jeden
   Befund "alt ok, neu falsch", bevor Schritt 8 folgt.
8. **Gegenprobe.** `check.py` erneut, Exit 0. In die Antwort an den User: Groesse vorher und nachher und die
   Auswertungstabelle aus Schritt 7.

Gibt es unter Windows kein `python3`, nimm `py -3`. Lies vor einer Bereinigung
[`references/pitfalls.md`](references/pitfalls.md).

## Zuordnung

Zwei Fragen je Satz:

1. **Aendert er, was ein Agent auf dieser Ebene tut, und weiss der Agent das nicht schon** aus Code, dem Befehl des
   Repos oder einer hoeheren Ebene? Nein → streichen oder dorthin, wo es steht.
2. **Muss er in jeder Session dieser Ebene sitzen?** Nein → in den Skill, der in dem Moment laedt, auch wenn es eine
   Handlungsregel ist. In der CLAUDE.md bleibt eine Zeile *Bedingung · Skill*.

| Inhalt | Ziel | Beispiel |
|---|---|---|
| Regel fuer jede Session | bleibt, im Imperativ | "Route geaendert → im selben Commit `openapi.json`" |
| Regel fuer einen Moment (Release, Planung) | `SKILL.md` des Skills, nicht nur eine Unterdatei | Skill `release` |
| Beschreibung des Stands (Module, Typen, Ablaeufe) | Spec; steht es dort: streichen | "`Cart` haelt die Positionen …" |
| Warum, Anlass, Datum, PR-Nummer, Zitat | Decision; gibt es eine: dort ergaenzen | "… weil der Import doppelt lief" |
| Wissen zum Nachschlagen (Setup, Stoerungen) | Skill oder Note | Zertifikat erneuern |
| Uebergangszustand ("noch nicht", "vorerst") | Karte oder Plan | "Heute gibt es keinen macOS-Job" |
| Aus Code, Konfiguration, Befehl des Repos ablesbar | streichen | Pfadlisten der Workflows |
| Steht schon auf einer hoeheren Ebene | streichen, hoechstens `→ <ebene> → "<abschnitt>"` | "Code ist englisch" |
| Abweichung von einer hoeheren Ebene | bleibt, als Abweichung benannt | "Abweichend vom Workspace: …" |

**Bei geteilten Dateien zaehlt die persoenliche Ebene nicht als hoehere Ebene.** Andere arbeiten ohne deine
`~/.claude/CLAUDE.md`. Verdichte eine doppelte Regel dort, aber streich sie nicht. Aus demselben Grund wandert Text
einer geteilten Datei nur an ein Ziel, das alle haben, nie nur nach `~/.claude`.

Wo Spec, Decision und Karte liegen, sagt das Repo, etwa `.docs/`. Gibt es dort die Skills `docs` und `spec`, gelten sie.

## Befund-Format

| Abschnitt | Groesse | Art | Ziel | Bleibt in der CLAUDE.md |
|---|---|---|---|---|
| "Workflows" | 6 KB | Beschreibung + Regel + Warum | Decision; Pfadlisten weg | "Vor dem Merge von Hand starten." |

Darunter: Groesse vorher, erwartete Groesse nachher, Grenze der Ebene. Nach der Umsetzung zusaetzlich die
Auswertungstabelle *Frage · alt · neu · Befund*.
