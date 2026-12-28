# Bausteine

**1. Unterscheide Zustaende mit `switch` und `return`.** Der Linter verlangt jeden Fall.

```tsx
function Orders(props: Omit<OrdersPageProps, 'titleRef'>) {
    const { state, onAction } = props;
    switch (state.kind) {
        case 'loading':
            return <Placeholder />;
        case 'empty':
            return <p>Noch keine Bestellungen</p>;
```

„Laedt“ steht in der Zeile darueber, siehe Regel 12.
Pruefung: `switch-exhaustiveness-check` und der Compiler (TS7030).

**2. Schreib Bedingungen im JSX als echten Boolean.** `{count && <b>neu</b>}` zeichnet bei null eine `0`.
Beispiel: `state.staleSince !== undefined && …` oder `count > 0 && …`.
Pruefung: Linter mit `no-leaked-conditional-rendering`.

**3. Nimm die Kennung als `key`, nie den Platz.**

```tsx
                    <div inert={state.isTurning}>
                        {state.rows.map(row => (
                            <OrderRow
                                key={row.id}
                                content={row}
                                onAction={action => onAction(toPageAction(action, row.id))}
                            />
                        ))}
                    </div>
```

`inert` sperrt die alten Zeilen beim Blaettern (`ui-data` 12) fuer Maus, Tastatur und Vorlesen.

Nach einem gescheiterten Blaettern bleibt `isTurning` stehen, daneben zeigt `turnError` den Fehler mit „Erneut
versuchen“, siehe Regel 12. Beides steht ausserhalb von `inert`.

Mit dem Platz als `key` ist nach einer neuen ersten Zeile die falsche aufgeklappt.
Pruefung: Linter mit `no-missing-key` und `no-array-index-key`. Einen Platz, der in einem Text steckt, sieht er nicht.

**4. Halt im Formular nur die Aenderung, mit Text und Version, bei denen sie begann.** Alles andere wird bei jedem Lauf
berechnet. So zeigt das Formular ohne Aenderung von selbst den neuen Serverstand.

```tsx
    const { address, version, save, conflict } = content;
    const titleRef = useRef<HTMLHeadingElement>(null);
    const [draft, setDraft] = useState<Draft | undefined>(undefined);

    // Saved for good: a later failure must not bring the old text back.
    if (save.kind === 'saved' && draft !== undefined && draft.version < save.version) {
        setDraft(undefined);
    }
    const isLocked = save.kind === 'sending' || content.isSignedOut;
    const shown = draft ?? { address, begun: address, version };
    const isBehind = conflict !== undefined && shown.version < conflict.version;

    const edit = (change: Partial<Address>): void => {
        const next = { ...shown.address, ...change };
        const isBack = isSame(next, shown.begun);
        setDraft(isBack ? undefined : { ...shown, address: next });
        onAction({ type: isBack ? 'discard' : 'edit' });
    };
```

- Das Feld zeigt `value={textOf('street')}`, `onChange` ruft `edit`, das Absenden meldet Text und Version. `textOf` ist
  `shown.address.street`, nur nach 401 nicht immer, siehe Regel 11 in [queries](queries.md).
- Wer den Text zuruecknimmt, hat keinen Entwurf mehr. Verglichen wird mit `begun`, nicht mit dem neuen Serverstand.
- `saved` traegt die neue Version und beendet den Entwurf fuer immer. React erlaubt `setDraft` beim Zeichnen, wenn eine
  Bedingung davor steht.
- „Neuen Stand uebernehmen“ ist `setDraft(undefined)` und meldet `{ type: 'discard' }`. „Meine Eingabe behalten“ setzt
  Text und Version aus dem Konflikt als neuen Beginn.
- `content.isUnread` zeigt neben der Eingabe, dass der neue Stand noch fehlt (`ui-forms` 13). „Erneut versuchen“ setzt
  den Fokus auf die Ueberschrift und meldet `{ type: 'readAgain' }` mit Text und Version wie das Absenden.
- Sperr waehrend des Sendens die Felder mit `readOnly` und die Knoepfe mit `aria-disabled`, und pruef im Handler
  `isLocked`. `<fieldset disabled>` und `disabled` nehmen dem Knopf den Fokus.
- Nimm nicht `useState(props.content.address)`. Es liest nur beim ersten Lauf, das Formular zeigt nie einen neuen Stand.
- Zieh den Stand auch nicht mit einem Effekt nach. Er ueberschreibt, was der Nutzer gerade tippt.

Pruefung: Bausteintest. Den Effekt meldet der Linter mit `set-state-in-effect`, `useState(props.…)` nicht.

**5. Gib dem Formular eines anderen Datensatzes einen anderen `key`.** Sonst wird der Text der ersten Bestellung zur
zweiten gespeichert.

```tsx
// key: another order gets a new form, or the text typed for the first would be saved to it.
export function AddressArea(props: { readonly id: OrderId }) {
    return <AddressOfOrder key={props.id} id={props.id} />;
}
```

Pruefung: Test nach `ui-forms` 5.

**6. Setz einen Effekt nur fuer die Welt ausserhalb von React ein, etwa `document` oder einen Strom.**

```tsx
    useEffect(() => {
        document.documentElement.lang = 'de';
        document.documentElement.style.colorScheme = props.theme;
    }, [props.theme]);
```

Was sich aus Props ergibt, ist eine Variable im Rumpf. Was auf einen Klick folgt, steht im Handler.
Pruefung: Linter mit `set-state-in-effect` und `exhaustive-deps`, sonst Review.

**7. Reich Daten als Props, auch ueber mehrere Ebenen.** Werden es zu viele Rueckrufe, buendelt sie `onAction`. Ein
`createContext` ist ein Speicher neben den Props und braucht eine Decision.
Pruefung: Linter, `createContext` ist gesperrt.

**8. Bau einen Dialog aus Base UI und lass ihn von aussen oeffnen.** `content` ist `undefined`, solange niemand fragt.
So zeigt der Katalog den offenen Dialog ohne Klick.

```tsx
export function CancelDialog(props: CancelDialogProps) {
    const { content, onAction } = props;
    const close = (open: boolean): void => {
        if (!open && content?.state.kind !== 'sending') {
            onAction({ type: 'close' });
        }
    };
    return (
        <AlertDialog.Root open={content !== undefined} onOpenChange={close}>
            <AlertDialog.Portal>
                <AlertDialog.Backdrop />
                <AlertDialog.Popup finalFocus={props.focusAfterRef ?? true}>
                    {content && (
                        <Question
                            content={content}
                            onConfirm={() => onAction({ type: 'confirm' })}
                        />
                    )}
                </AlertDialog.Popup>
            </AlertDialog.Portal>
        </AlertDialog.Root>
    );
}
```

- Eine Rueckfrage ist `AlertDialog`: Der Fokus beginnt auf „Abbrechen“, ein Klick daneben schliesst nicht.
- `onOpenChange` meldet auch Escape. Waehrend des Sendens geht nichts zu.
- Nach „Abbrechen“ geht der Fokus zurueck auf den Knopf. Nach dem Stornieren gibt es ihn gleich nicht mehr, dann reicht
  der Container die Ueberschrift als `focusAfterRef` hinein.
- „Abbrechen“ ist `AlertDialog.Close`. „Stornieren“ ist es nicht: Der Container schliesst erst nach der Antwort, und
  eine Ablehnung bleibt im Dialog stehen.
- Sperr „Stornieren“ mit `focusableWhenDisabled`. Ein gewoehnlicher gesperrter Knopf verliert den Fokus, und die
  Tastatur steht ausserhalb des Dialogs:

```tsx
            <Button disabled={isSending} focusableWhenDisabled onClick={props.onConfirm}>
                Stornieren
            </Button>
```

Pruefung: Bausteintest fuer Escape, Rueckkehr des Fokus und Senden. Ob Tab im Dialog bleibt, die Seite dahinter ruht und
der Fokus das Sperren uebersteht, zeigt nur ein Browser.

**9. Nimm fuer einen Link in einer View [`PlainLink`](../templates/src/shared/plain-link/PlainLink.tsx).** Der `Link`
des Routers braucht im Katalog einen Router.

```tsx
            <PlainLink href={props.content.href} onFollow={() => props.onAction({ type: 'open' })}>
                {props.content.title}
            </PlainLink>
```

`href` ist `orderPath(order.id)` aus `model.ts`. Auf „open“ navigiert der Container mit der typisierten Route, siehe
[queries](queries.md).
Pruefung: Test gegen das echte Backend: Der Klick fuehrt zur Adresse aus `href`, mit Strg bleibt die Seite.

**10. Gib der Ueberschrift eine Ref und setz den Fokus dorthin, wenn der ausloesende Knopf verschwindet.**

```tsx
export function OrdersPage({ titleRef, ...rest }: OrdersPageProps) {
    return (
        <>
            <h1 ref={titleRef} tabIndex={-1}>Bestellungen</h1>
            <p role="status">{statusOf(rest.state)}</p>
            <p role="alert">{errorOf(rest.state)}</p>
            <Orders {...rest} />
        </>
    );
}
```

- Der Container haelt `titleRef = useRef<HTMLHeadingElement>(null)`. „Erneut versuchen“ ruft
  `titleRef.current?.focus()`, denn der Knopf verschwindet, sobald „Laedt“ erscheint.
- Der Name endet auf `Ref`, auch als Prop. Reich die Ref getrennt weiter: Nach `props.titleRef` im JSX haelt der Linter
  ganz `props` fuer eine Ref (`react-hooks/refs`).
- Nach einem Seitenwechsel setzt [`focus-title.ts`](../templates/src/focus-title.ts) den Fokus auf das `<h1>`.
  `createShopRouter` ruft `focusTitle(router)` einmal auf.
- Das `<h1 tabIndex={-1}>` steht schon da, waehrend der Bereich noch laedt. Bei der Bestellung steht es deshalb in der
  Route ueber dem Container.
- Verschwindet mit dem Knopf das ganze Formular, etwa nach 403, ruft der Container `focusHeading()` aus derselben Datei.
- `preventScroll` laesst beim Zurueck die Scrollposition stehen, die der Browser wiederherstellt.

Pruefung: Test mit `document.activeElement` nach `ui-look` 18 und 19. `happy-dom` laesst den Fokus auf einem Knopf mit
`disabled`, der Browser nicht. Pruef im Test deshalb `matches(':disabled')`.

**11. Bau einen Grundbaustein (`ui-building` 9) mit einfachen Props und `children: ReactNode`.** Beispiele sind
`PlainLink` aus Regel 9 und `Button` aus `ui-building`.

- `aria-disabled={props.isLocked}` schreibt React als `"true"` und `"false"`.
- Ein `<button>` mit `disabled` nimmt keinen Fokus an. Nimm es nirgends.

Pruefung: Bausteintest des gesperrten Knopfs, dazu der Compiler.

**12. Halt fuer `ui-look` 21 zwei feste Stellen in der Seite und wechsle nur ihren Text.** `<p role="status">Lädt</p>`
in einem Zweig entsteht erst mit seinem Text und bleibt oft stumm.

```tsx
const statusOf = (state: OrdersPageState): string | undefined => {
    if (state.kind === 'loading') {
        return 'Lädt';
    }
    if (state.kind !== 'filled' || state.turnError !== undefined) {
        return undefined;
    }
    if (state.isTurning) {
        return 'Nächste Seite lädt';
    }
    return state.staleSince && `Keine Verbindung, Stand von ${state.staleSince}`;
};
```

- Die Stellen stehen in Regel 10 ueber dem Bereich. `errorOf` nennt genauso `message` oder `turnError`.
- Sie zeigen den Text auch an. Der Bereich darunter wiederholt ihn nicht, beim Laden zeichnet er nur den Platzhalter mit
  `aria-hidden="true"`, bei einem Fehler nur „Erneut versuchen“.
- Blende sie leer nicht mit `display: none` aus, sonst sind sie fuer das Vorleseprogramm nicht da.
- An einem Feld steht das `<span role="alert">` ebenso immer da. Seine `id` nennt das Feld in `aria-describedby`.

Pruefung: Bausteintest. Er wechselt von „laedt“ zu „blaettert“ und findet dasselbe Element mit neuem Text.

**13. Bau eine Auswahl mit Suche (`ui-fields` 5) aus `Combobox` von Base UI.** So sieht ein `CountryField` innen aus:

```tsx
        <Combobox.Root
            items={props.countries}
            value={props.value ?? null}
            onValueChange={country => props.onChange(country ?? undefined)}
            itemToStringLabel={country => country.name}
            isItemEqualToValue={(item, value) => item.code === value.code}
            filter={(country, query) => isFoundBy(
                query,
                country.name,
                country.code,
            )}
            autoHighlight
        >
            <label>
                {props.label}
                <Combobox.Input />
            </label>
            <Combobox.Clear aria-label={`${props.label} leeren`}>×</Combobox.Clear>
            <Combobox.Portal>
                <Combobox.Positioner>
                    <Combobox.Popup>
                        <Combobox.Empty>Keine Treffer</Combobox.Empty>
                        <Combobox.List>
                            {(country: Country) => (
                                <Combobox.Item key={country.code} value={country}>
                                    <img src={`/flags/${country.code}.svg`} alt="" width={24} height={16} />
                                    {country.name}
                                </Combobox.Item>
                            )}
                        </Combobox.List>
                    </Combobox.Popup>
                </Combobox.Positioner>
            </Combobox.Portal>
        </Combobox.Root>
```

- `filter` mit `isFoundBy` aus dem Skill `typescript`: Die eingebaute Suche kennt das Kuerzel nicht und findet auf
  Deutsch mit „osterreich“ kein „Österreich“.
- `Select` mit Suche heisst in der Doku von Base UI 1.10 noch „Preview“. Nimm es nicht.
- Suche auf dem Server (`ui-fields` 6): `filteredItems` bekommt die Treffer, `items` dazu den gewaehlten Wert. Sonst
  fehlt sein Name.
- Mehrfachauswahl: `multiple`, das Gewaehlte zeigen `Combobox.Chips`.
- Einen Kalender hat Base UI nicht. Nimm `<input type="date">`: Es laesst sich eintippen, oeffnet den Kalender des
  Browsers und liefert `2027-05-03`. Halb getippt liefert es `''`, `validity.badInput` unterscheidet das von „leer“.
  Schon bei der ersten Ziffer des Jahres meldet es `0002-05-03`, pruef deshalb erst beim Verlassen. Ob der Tag oder der
  Monat vorn steht, bestimmt der Browser: Der Wochentag als Text daneben zeigt, was gemeint ist.
- Fuer Geld nimm ein Textfeld, nicht `NumberField`, siehe `fields` 2 im Skill `typescript`.

Pruefung: Im Browser nur mit der Tastatur suchen, waehlen, abbrechen und leeren. Mit `fireEvent` in `happy-dom` ging die
Liste nicht auf.
