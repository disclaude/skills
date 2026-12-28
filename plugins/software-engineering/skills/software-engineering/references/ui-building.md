# Oberflaeche: einen Baustein bauen

Ein Baustein zeigt einen Inhalt und meldet, was der Nutzer will. Zu den Ebenen siehe [ui-components](ui-components.md).

Ein Ordner je Baustein, immer dieselben Namen:

| Datei in `order/order-row/` | Inhalt |
|---|---|
| `types.ts` | `OrderRowContent`, `OrderRowAction`, die Zustaende |
| `model.ts` | `toOrderRow(order, now)` |
| `model.test.ts` | prueft `model.ts` gegen `states.ts` |
| `OrderRow.tsx` | der Baustein und seine Teile |
| `order-row.css` | Aussehen, nur Tokens |
| `states.ts` | Beispieldaten fuer Katalog und Tests |
| `OrderRow.stories.tsx` | ein Bild je Zustand |
| `OrderRow.test.tsx` | Bausteintest, nur im Fall von Regel 2 in [tests-ui](tests-ui.md) |

Die Dateinamen gelten im Web. In Swift gelten dieselben Ebenen und Regeln, die Dateinamen nennt der Skill dort.

```tsx
// types.ts
export type OrderState =
    | { readonly kind: 'open'; readonly shipsIn: string; readonly canCancel: boolean }
    | { readonly kind: 'cancelled'; readonly at: string; readonly reason: string | undefined }
    | { readonly kind: 'unknown' };

export type OrderRowContent = {
    readonly id: OrderId;
    readonly title: string;
    readonly href: string;
    readonly customer: string;
    readonly total: string;
    readonly state: OrderState;
};

export type OrderRowAction = { readonly type: 'open' } | { readonly type: 'cancel' };

// OrderRow.tsx
export function OrderRow(props: OrderRowProps) {
    return (
        <article className="order-row" data-state={props.content.state.kind}>
            <PlainLink href={props.content.href} onFollow={() => props.onAction({ type: 'open' })}>
                {props.content.title}
            </PlainLink>
            <Meta customer={props.content.customer} total={props.content.total} />
            {props.content.state.kind === 'open' ? (
                <Actions state={props.content.state} onCancel={() => props.onAction({ type: 'cancel' })} />
            ) : (
                <Closed state={props.content.state} />
            )}
        </article>
    );
}

function Actions(props: { readonly state: OpenState; readonly onCancel: () => void }) {
    return (
        <span>
            Versand {props.state.shipsIn}{' '}
            <Button isLocked={!props.state.canCancel} onPress={() => props.onCancel()}>
                Stornieren
            </Button>
        </span>
    );
}
```

`canCancel` kommt fertig vom Backend, siehe Regel 8 in [ui-components](ui-components.md). Ist es `false`, bleibt der
Knopf gesperrt stehen, im Katalog als `locked`.
`PlainLink` ist ein echter Link, der den Router nicht kennt. Er und `Button` sind Grundbausteine, siehe Regel 9.
`Closed` bekommt die uebrigen Faelle und schreibt „Storniert“ oder „Unbekannt“. Bei „Unbekannt“ zeigt die Zeile keinen
Knopf, die Detailseite sperrt ihn. `content` traegt die Kennung, damit die Seite sie zur Aktion der Zeile ergaenzen
kann. Der Baustein zeigt und meldet sie nicht.

**1. Gib einem fertigen Baustein `content` und lass ihn ueber ein einziges `onAction` mit einer Union melden.** Teile
haben einzelne Callbacks nach der Absicht.
Beispiel: `OrderRow` meldet `{ type: 'cancel' }`, sein Teil `Actions` hat `onCancel`.
Ein Baustein ohne Aktionen hat kein `onAction`.
Beispiel: `OrderTotals` zeigt nur Betraege und bekommt nur `content`.
Ausnahme sind Grundbausteine, siehe Regel 9, und fachliche Felder, siehe Regel 2 in [ui-fields](ui-fields.md).
Pruefung: Review der Props. Der Compiler zeigt dem Container jede neue Aktion, wenn er alle Faelle behandelt.

**2. Gib einem Teil nur den Fall, fuer den es gilt.**
Beispiel: `Actions` nimmt nur `open`. Einen Knopf „Stornieren“ an einer stornierten Bestellung lehnt der Compiler ab.
Pruefung: Der Compiler, wenn der Typ des Teils nur diesen Fall nennt.

**3. Setz den Baustein aus Teilen zusammen und lass sie in seiner Datei.** Exportier sie erst, wenn eine zweite Stelle
sie anders zusammensetzt.
Beispiel: `Meta`, `Actions` und `Closed` stehen in `OrderRow.tsx`. Braucht die Druckansicht `Meta` allein, wird es
exportiert.
Pruefung: Review. Ein exportiertes Teil ohne zweite Stelle ist ein Befund.

**4. Gib einem Baustein hoechstens zwei Schalter fuer das Aussehen.** Danach wird es ein eigener Baustein, oder der
Aufrufer gibt den Inhalt als `children` hinein.
Beispiel: `compact` und `selected` sind in Ordnung. Kommt `withoutHeader` dazu, teilst du.
Pruefung: Review.

**5. Haeng das Aussehen in CSS an den Zustand, nicht an Bedingungen im Code.**
Beispiel: `.order-row[data-state="cancelled"]` macht den Titel blass, der Code setzt nur `data-state`.
Ohne CSS, etwa in einer nativen App, waehlt eine Stelle je Teil das Aussehen aus dem Zustand und behandelt jeden Fall.
Beispiel: Eine Funktion gibt zu „storniert“ die blasse Farbe aus den Tokens zurueck. Im Titel steht keine Bedingung.
Pruefung: Review. Eine Klasse oder ein Stil aus einer Bedingung ist ein Befund.

**6. Richte einen Baustein nach seiner eigenen Breite und gib ihm keinen Aussenabstand.** So passt er in jede Seite.
Beispiel: `@container` statt `@media`. Den Abstand zwischen den Zeilen setzt die Liste mit `gap`.
Beispiel: In einer nativen App misst die Zeile sich selbst, nicht das Fenster.
Pruefung: Im Web findet der Test aus Regel 1 in [ui-look](ui-look.md) `@media` mit Breite. `margin` am aeussersten
Element findet das Review.

**7. Halt im Baustein nur Fluechtiges.** Was ein Bild im Katalog zeigen muss, kommt von aussen.
Ausnahme ist der Entwurf eines Formulars, siehe Regel 1 in [ui-forms](ui-forms.md).
Beispiel: Hover und Fokus bleiben innen, ausgewaehlt und aufgeklappt kommen ueber die Props.
Pruefung: Review. Laesst sich ein Bild nur durch einen Klick zeigen, liegt der Zustand falsch.

**8. Lass einen Baustein im Fachgebiet entstehen und zieh ihn erst bei der zweiten Verwendung mit gleicher Bedeutung
nach `shared/`.**
Beispiel: Zahlungsstatus und Lieferstatus sehen gleich aus, bedeuten aber Verschiedenes. Sie bleiben getrennt.
Ausnahme sind Grundbausteine, siehe Regel 9, und fachliche Felder wie Land oder Telefon, siehe Regel 2 in
[ui-fields](ui-fields.md). Ihre Bedeutung ist ueberall dieselbe.
Pruefung: Review.

**9. Bau Knopf, Eingabefeld und Link als Grundbausteine und leg sie von Anfang an nach `shared/`.** Ein Grundbaustein
kennt kein Fachgebiet, seine Bedeutung ist ueberall dieselbe. Er entsteht, sobald ihn der erste Baustein braucht.

| | Baustein | Grundbaustein |
|---|---|---|
| Bekommt | `content` | einfache Props und `children` |
| Meldet | ein `onAction` nach der Absicht | einzelne Callbacks nach der Bedienung, etwa `onPress` |
| Dateien | alle aus der Tabelle oben | ohne `types.ts`, `model.ts` und `model.test.ts` |
| Feste Woerter | stehen in ihm | kommen von aussen |

```tsx
// shared/button/Button.tsx
/** Starts an action. Does not decide whether it is allowed, the caller does. For a way to a page use `PlainLink`. */
export function Button(props: ButtonProps) {
    const press = (): void => {
        if (!props.isLocked) {
            props.onPress();
        }
    };
    return (
        <button type="button" aria-disabled={props.isLocked} onClick={press}>
            {props.children}
        </button>
    );
}
```

Gesperrt behaelt der Knopf den Fokus und nimmt nur keinen Klick an, siehe Regel 18 in [ui-look](ui-look.md). Mit
`disabled` ueberspringt ihn die Tastatur. Er zeigt die Sperre nicht nur blasser, sondern etwa auch mit gestricheltem
Rand, siehe Regel 5 dort.
Beispiel: `PlainLink` bekommt `href`, `onFollow` und `children`. Wie er gebaut ist, zeigt der Skill des Frameworks.
Seine Bilder im Katalog hat er wie jeder Baustein, `states.ts` haelt dafuer die Props.
Gegenbeispiel: Eine Auswahl fuer den Lieferstatus kennt ein Fachgebiet. Sie ist kein Grundbaustein, fuer sie gilt
Regel 8.
Pruefung: Review. Ein Fachwort in einem Grundbaustein ist ein Befund, ebenso ein `<button>` in einem Baustein, wenn es
`Button` gibt. Ein Bausteintest klickt den gesperrten Knopf an: Der Fokus bleibt, gemeldet wird nichts.

**10. Schreib ueber jeden Baustein in `shared/` einen kurzen Kommentar: wofuer er da ist, was er nicht tut und welcher
stattdessen passt.** Ein Baustein eines Fachgebiets bekommt keinen. Der Kommentar steht direkt ueber der Komponente. Was
der Katalog davon zeigt, sagt der Skill des Frameworks. Schreib den Satz fuer den Katalog nicht ein zweites Mal.
Beispiel: Ueber `PlainLink` steht

```tsx
/** A link in a view. Does not navigate itself, the container does. For actions use `Button`. */
```

Gegenbeispiel: `OrderRow` liegt in `order/` und hat keinen.
Pruefung: Review. Ein Baustein in `shared/` ohne diesen Kommentar ist ein Befund, ebenso einer im Fachgebiet mit ihm.
