# Oberflaeche: Aussehen, Bedienbarkeit, Katalog

## Aussehen

**1. Nimm Farben, Schriftgroessen, Abstaende, Radien und Ebenen aus Tokens.** Einmaliges Layout darf feste Werte haben.
Beispiel: `var(--space-3)` statt `12px`. Eine Spaltenbreite von `320px` ist erlaubt.
Pruefung: Im Web findet ein Test ueber alle CSS-Dateien feste Farbwerte und `@media` mit Breite, in einer nativen App
der Linter die Farbwerte. Feste Abstaende und Schriftgroessen findet im Web das Review. In einer nativen App zaehlt sie
ein Test, die Zahl darf nur sinken.

**2. Nenn Farben und Ebenen nach ihrem Zweck und leg Hell und Dunkel von Anfang an fest.** Das gilt in jedem neuen
Projekt, auch bei internen Werkzeugen, weil Nachruesten teurer ist. Abstaende und Schriftgroessen duerfen eine Skala
sein.
Beispiel: `danger`, nicht `red-600`. `--space-3` ist erlaubt.
Pruefung: Im Web findet derselbe Test jede Farbe in Hell und in Dunkel, sonst das Review. Es prueft auch die Namen.

## Bedienbarkeit

**3. Mach alles mit der Tastatur bedienbar und den Fokus sichtbar.** Klickbares ist ein echter Knopf oder Link.
Beispiel: Die Zeile einer Bestellung enthaelt einen Link, kein `onClick` auf der Zeile.
Links und die Wege des Fokus stehen in den Regeln 17 bis 19.
Pruefung: Linter findet Klicks ohne Tastaturweg. Dass der Fokus sichtbar ist, prueft das Review.

**4. Gib jedem Bedienelement einen Namen und jedem Feld eine Beschriftung.**
Beispiel: Der Papierkorb heisst „Bestellung loeschen“.
Pruefung: Linter findet fehlende Namen.

**5. Zeig einen Zustand nie nur mit einer Farbe, sondern auch mit Wort oder Form.**
Beispiel: Rotes Symbol plus „Abgelehnt“.
Pruefung: Review am Katalogbild.

**6. Halt den Kontrast ein: Text 4,5 : 1, grosse Schrift und Bedienelemente 3 : 1.** Massstab ist WCAG 2.2 AA.
Beispiel: Die Liste der Paare nennt „`danger` auf `surface`“, nicht jede Farbe gegen jede.
Pruefung: Im Web rechnet derselbe Test diese Liste in Hell und Dunkel nach, sonst das Review.

**7. Mach Klickflaechen auf Touch mindestens 44 x 44 gross, mit der Maus mindestens 24 x 24.** 44 folgt Apples
Empfehlung, 24 folgt WCAG 2.2 AA. Links im Fliesstext sind ausgenommen.
Beispiel: Das kleine X bekommt mehr Rand, das Symbol bleibt klein.
Pruefung: Review in Handybreite.

**8. Zeig keine Animationen, wenn der Nutzer weniger Bewegung eingestellt hat.**
Beispiel: `prefers-reduced-motion`
Pruefung: Review mit eingeschalteter Einstellung.

Hat ein Repo alte Verstoesse, gilt die Restliste aus [ground-rules](ground-rules.md), Abschnitt „Bestand“.

## Katalog

Der Katalog zeigt Bausteine und Seiten ohne Backend, im Web etwa mit Storybook. Ein Bild ist eine Story.

```ts
// order/order-list/states.ts
export type OrderListStateKey =
    | 'loading'
    | 'empty'
    | 'noMatches'
    | 'error'
    | 'filled'
    | 'turning'
    | 'stale'
    | 'extreme';

export const orderListStates: Readonly<Record<OrderListStateKey, OrderListState>> = {
    loading: { kind: 'loading' },
    empty: { kind: 'empty', filtered: false },
    noMatches: { kind: 'empty', filtered: true },
    error: { kind: 'error', message: 'Die Bestellungen lassen sich gerade nicht laden.' },
    filled: { kind: 'filled', rows: threeRows, isTurning: false },
    turning: { kind: 'filled', rows: threeRows, isTurning: true },
    stale: { kind: 'filled', rows: threeRows, isTurning: false, staleSince: '14:02' },
    extreme: { kind: 'filled', rows: hundredRowsWithLongNames, isTurning: false },
};
```

**9. Zeig jeden Baustein und jede Seite einmal je Zustand: laedt, leer, Fehler, gefuellt.** Dazu „keine
Treffer“, „veraltet“ und „blaettert“, wo es das gibt. Was nichts laedt, braucht die Bilder fuer Laden und Fehler nicht.
Beispiel: Die Seite „Bestellungen“ hat sieben Bilder. Die Zustaende ihrer Aktionen kommen dazu, etwa `rejected`, siehe
Regeln 7 und 8 in [use-cases](use-cases.md).
Pruefung: Regel 12.

**10. Zeig dazu ein Bild mit extremen Daten.**
Beispiel: Ein sehr langer Kundenname und 100 Zeilen.
Pruefung: Review. Nichts laeuft ueber oder verdeckt anderes.

**11. Schreib die Beispieldaten einmal in den Ordner des Bausteins, Katalog und Tests lesen dieselbe Datei.** TypeScript
reicht, JSON lohnt sich nur mit einer Swift-App daneben.
Beispiel: `states.ts` in `order/order-list/`, siehe [ui-building](ui-building.md).
Pruefung: Review. Beispieldaten im Bild selbst sind ein Befund.

**12. Lass einen Zustand ohne Bild den Build brechen.**
Beispiel: Kommt `paused` dazu, uebersetzt der Code erst wieder, wenn es Beispieldaten und Bild dafuer gibt.
Pruefung: Der Compiler, ueber einen Typ, der zu jedem Schluessel ein Bild verlangt.

**13. Lass den Katalog nie mit dem Backend sprechen, er braucht auch keinen Query-Cache.**
Beispiel: Braucht ein Bild einen Query-Cache, laedt die View selbst. Teil sie nach Regel 1 in
[ui-components](ui-components.md).
Pruefung: Architekturtest oder Linter. Kein Bild importiert Abfragen.

**14. Mach Hell und Dunkel sowie schmale, Handy- und Fensterbreite umschaltbar und gib jedem Bild eine eigene Adresse.**
Beispiel: 320, 390 und 1280 Pixel, zu 320 siehe Regel 22. Ein Link im Pull Request fuehrt direkt auf „Fehler“.
Pruefung: Review.

**15. Pruef in der CI vor jedem Merge die Typen und bau den Katalog, wenn sich die Oberflaeche geaendert hat.** Dann
laeuft auch die Pruefung aus Regel 20.
Beispiel: Eine reine Aenderung am Backend kostet keine Minuten fuer den Katalog.
Baut der Katalog einer nativen App nicht in der CI, laeuft er vor dem Merge auf einem passenden Rechner. Der Pull
Request nennt Ergebnis und Commit.
Beispiel: „Katalog und App auf dem Mac gebaut, Commit abc123, gruen“.
Pruefung: Die CI selbst. Ein kaputtes Bild macht den Lauf rot.

**16. Bau in Swift eine Katalog-App.**
Beispiel: Eine eigene App listet alle Bausteine und Seiten mit ihren Zustaenden. Ein Startargument oeffnet ein Bild
direkt, das ersetzt die Adresse aus Regel 14.
Pruefung: Review. Jeder Baustein ist dort eingetragen.

## Links und Fokus

**17. Mach aus allem, was zu einer anderen Seite fuehrt, einen Link mit echter Adresse.** Der Anzeige-Typ traegt sie als
`href`, der Baustein meldet den Klick, der Container navigiert.
Beispiel: Strg und Klick auf „Bestellung 4711“ oeffnet einen neuen Tab, ein gewoehnlicher Klick laedt nicht neu.
Eine native App hat keine Adressen. Dort ist es ein Knopf, der das Oeffnen meldet.
Beispiel: „Bestellung 4711“ meldet `open`, das Modell oeffnet die Bestellung.
Pruefung: Review. Ein Knopf, der im Web zu einer anderen Seite fuehrt, ist ein Befund.

**18. Verlier den Fokus nach einer Aktion nie.** Ist der ausloesende Knopf danach weg, geht der Fokus an eine benannte
Stelle, etwa die Ueberschrift. Ein gesperrter Knopf behaelt ihn: Er bleibt fokussierbar und nimmt nur keinen Klick an.
Beispiel: Nach dem Stornieren gibt es den Knopf in der Zeile nicht mehr, der Fokus steht auf „Bestellungen“. Nach
„Abbrechen“ steht er wieder auf „Stornieren“.
Pruefung: Ein Test je Aktion, die ihren Knopf entfernt oder sperrt, prueft das fokussierte Element.

**19. Setz den Fokus nach einem Seitenwechsel auf die Ueberschrift der neuen Seite.** So machen Tastatur und
Vorleseprogramm dort weiter. Das gilt auch fuer Zurueck, die Seite behaelt dabei ihre Scrollposition. Beim ersten Laden
und wenn sich nur Filter oder Seitenzahl aendern, bleibt er, wo er ist.
Beispiel: Du oeffnest Bestellung 4711, der Fokus steht auf „Bestellung“. Die naechste Tabulatortaste fuehrt ins erste
Feld.
Ausnahme: In einer nativen App darf die Ueberschrift den Fokus auch beim ersten Laden bekommen. Auf dem Mac nimmt ihn
sonst das erste Bedienelement.
Pruefung: Ein Test oeffnet eine Seite, geht zurueck und wechselt die Seitenzahl.

## Automatische Pruefung, Vorlesen, schmale Breite

**20. Lass axe vor dem Merge jedes Bild im Katalog pruefen, in Hell und in Dunkel. Jeder Fund bricht den Build.** Das
gilt wie Regel 15 nur, wenn sich die Oberflaeche geaendert hat.
Beispiel: Dem Papierkorb fehlt der Name. Der Lauf nennt das Bild, die Regel `button-name` und die Stelle.

| Einstellung | Grund |
|---|---|
| Regeln fuer WCAG 2.2 AA einschalten, auch `target-size` | Von selbst laeuft `target-size` nicht. |
| Regeln zur ganzen Seite ausschalten: `region`, `landmark-one-main`, `page-has-heading-one` | Ein Bild ist nur ein Stueck der Seite. |
| `body` hat eine Hintergrundfarbe aus den Tokens | Sonst kann axe den Kontrast nicht sicher berechnen. |

Was axe nur fuer unsicher haelt, bricht den Build nicht. Eine Ausnahme gilt fuer eine Regel an einem Bild und nennt den
Grund. axe findet nur einen Teil der Fehler: Tastatur, Fokus, Vorlesen und die Breite aus Regel 22 prueft es nicht.
In einer nativen App nimmst du die Pruefung der Plattform.
Pruefung: Die CI, nach der Ausnahme in Regel 6 in [tests](tests.md) der eigene Pruefbefehl. Ein Knopf ohne Namen macht
den Lauf einmal zur Probe rot.

**21. Lass vorlesen, was ohne Seitenwechsel erscheint und den Fokus nicht bekommt.** Wer nichts sieht, erfaehrt es sonst
nie.

| Es erscheint | Mittel im Web |
|---|---|
| Stand, Erfolg, Zahl der Treffer | `role="status"`, wartet das laufende Vorlesen ab |
| Fehler nach einer Aktion | `role="alert"`, unterbricht es |
| etwas, das den Fokus bekommt, etwa ein Dialog | keins von beiden, es wird schon vorgelesen |

Das Element mit der Rolle steht vorher leer da, nur sein Text aendert sich. Kommt es erst mit dem Text dazu, bleibt es
oft stumm. Knoepfe stehen daneben, nicht darin.
Beispiel: Beim Blaettern wird „Naechste Seite laedt“ vorgelesen. Scheitert es, folgt der Grund, und „Erneut versuchen“
steht daneben.
Gegenbeispiel: Nach 403 steht der Fokus auf der Ueberschrift. Ein `alert` mit demselben Text laese ihn doppelt vor.
Die Meldung an einem Feld haengt ausserdem mit `aria-describedby` an ihm. So kommt sie auch, wenn der Nutzer spaeter
dorthin zurueckgeht.
Pruefung: Ein Bausteintest findet das Element ueber seine Rolle, wechselt den Zustand und sieht in demselben Element den
neuen Text. Wie es klingt, probiert das Review mit einem Vorleseprogramm aus.

**22. Lass bei 320 Pixel Breite nichts seitlich ueberlaufen.** So schmal wird ein Fenster mit 1280 Pixeln bei 400 %
Zoom. Nach unten zu scrollen ist in Ordnung. Massstab ist WCAG 2.2, 1.4.10.
Beispiel: Der lange Kundenname bricht um, „Stornieren“ rutscht unter den Betrag.
Ausgenommen ist, was zwei Richtungen braucht: Datentabelle, Karte, Diagramm, Video. Dann scrollt nur dessen eigener
Kasten, auch mit der Tastatur, nicht die Seite. Der Inhalt einer einzelnen Zelle passt trotzdem.
Pruefung: Der Lauf aus Regel 20 oeffnet jedes Bild auch bei 320 Pixeln und bricht ab, wenn die Seite breiter ist als das
Fenster. Abgeschnittenen Text findet das Review.
