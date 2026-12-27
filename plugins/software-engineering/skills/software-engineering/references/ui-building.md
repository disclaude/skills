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
    | { readonly kind: 'open'; readonly shipsIn: string }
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
```

`PlainLink` ist ein echter Link, der den Router nicht kennt. Wie er gebaut ist, zeigt der Skill des Frameworks.
`Closed` bekommt die uebrigen Faelle und schreibt „Storniert“ oder „Unbekannt“. `content` traegt die Kennung, damit die
Seite sie zur Aktion der Zeile ergaenzen kann. Der Baustein zeigt und meldet sie nicht.

**1. Gib einem fertigen Baustein `content` und lass ihn ueber ein einziges `onAction` mit einer Union melden.** Teile
haben einzelne Callbacks nach der Absicht.
Beispiel: `OrderRow` meldet `{ type: 'cancel' }`, sein Teil `Actions` hat `onCancel`.
Ein Baustein ohne Aktionen hat kein `onAction`.
Beispiel: `OrderTotals` zeigt nur Betraege und bekommt nur `content`.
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
Pruefung: Review.
