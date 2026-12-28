# Bausteine

**1. Lies Props als `props.x`, dort, wo du den Wert brauchst.** `function Row({ content })` und
`const content = props.content` lesen einmal und bleiben stehen.
Pruefung: Linter mit `solid/no-destructure` und `solid/reactivity`.

**2. Uebergib Werte, keine Zugriffsfunktionen.** `state={state()}`, nicht `state={state}`. So nimmt die View im Katalog
denselben einfachen Wert.
Pruefung: Der Compiler, weil der Typ der View kein `() => …` kennt.

**3. Unterscheide Zustaende im JSX.** Ein `if` oder `switch` mit `return` entscheidet einmal und nie wieder.

```tsx
            <Match when={props.state.kind === 'filled' && props.state}>
                {state => <Rows state={state()} onAction={props.onAction} />}
            </Match>
```

`&& props.state` gibt dem Inhalt nur diesen Fall, `state()` ist dann auf ihn eingeengt. Bei zwei Faellen reicht `? :`.
Pruefung: Linter mit `solid/components-return-once`.

**4. Gib jeder Liste einen Schluessel.** Die Uebersetzung in `model.ts` baut bei jedem Lesen neue Objekte. Ohne `keyed`
vergleicht `<For>` die Objekte, wirft also jede Zeile weg und mit ihr Fokus und offene Eingaben.

```tsx
            <div inert={props.state.isTurning}>
                <For each={props.state.rows} keyed={row => row.id}>
                    {row => (
                        <OrderRow
                            content={row()}
                            onAction={action =>
                                props.onAction(toPageAction(action, row().id))}
                        />
                    )}
                </For>
            </div>
```

`inert` sperrt die alten Zeilen beim Blaettern (`ui-data` 12) fuer Maus, Tastatur und Vorlesen.

Nach einem gescheiterten Blaettern bleibt `isTurning` stehen, daneben zeigt `turnError` den Fehler mit „Erneut
versuchen“, siehe Regel 12. Beides steht ausserhalb von `inert`.

| Liste | Form | `row` ist |
|---|---|---|
| Zeilen mit Kennung | `keyed={row => row.id}` | Funktion, `row()` |
| Feste Plaetze ohne Kennung, etwa sieben Wochentage | `keyed={false}` | Funktion, `row()` |
| Texte | ohne `keyed` | Wert, `row` |

Pruefung: Review. `<For>` ueber Objekte ohne `keyed` ist ein Befund.

**5. Halt im Formular nur die Aenderung, mit Text und Version, bei denen sie begann.** Alles andere wird berechnet. So
zeigt das Formular ohne Aenderung von selbst den neuen Serverstand.

```tsx
    const [draft, setDraft] = createSignal<Draft | undefined>(undefined);

    // Saved for good: a later failure must not bring the old text back.
    createEffect(() => {
        const { save } = props.content;
        return save.kind === 'saved' ? save.version : 0;
    }, saved => {
        setDraft(own => own !== undefined && own.version < saved ? undefined : own);
    });
    const isLocked = (): boolean =>
        props.content.save.kind === 'sending' || props.content.isSignedOut;
    const shown = (): Draft => {
        const { address, version } = props.content;
        return draft() ?? { address, begun: address, version };
    };
    const conflict = (): Conflict | false | undefined => {
        const known = props.content.conflict;
        return known && shown().version < known.version && known;
    };

    const edit = (change: Partial<Address>): void => {
        const next = { ...shown().address, ...change };
        const isBack = isSame(next, shown().begun);
        setDraft(isBack ? undefined : { ...shown(), address: next });
        props.onAction({ type: isBack ? 'discard' : 'edit' });
    };
```

- Das Feld zeigt `value={textOf('street')}`, `onInput` ruft `edit`, das Absenden meldet Text und Version. `textOf` ist
  `shown().address.street`, nur nach 401 nicht immer, siehe Regel 10 in [queries](queries.md).
- Wer den Text zuruecknimmt, hat keinen Entwurf mehr. Verglichen wird mit `begun`, nicht mit dem neuen Serverstand.
- `saved` traegt die neue Version und beendet den Entwurf fuer immer. Ein Effekt ist hier richtig, weil er nur loescht.
- „Neuen Stand uebernehmen“ ist `setDraft(undefined)` und meldet `{ type: 'discard' }`. „Meine Eingabe behalten“ setzt
  Text und Version aus dem Konflikt als neuen Beginn.
- `content.isUnread` zeigt neben der Eingabe, dass der neue Stand noch fehlt (`ui-forms` 13). „Erneut versuchen“ setzt
  den Fokus auf die Ueberschrift und meldet `{ type: 'readAgain' }` mit Text und Version wie das Absenden.
- Sperr waehrend des Sendens die Felder mit `readonly` und die Knoepfe mit `aria-disabled`, und pruef im Handler
  `isLocked`. `<fieldset disabled>` und `disabled` nehmen dem Knopf den Fokus.
- Nimm nicht `createSignal(() => props.content.address)`. Ein solches Signal springt bei jedem neuen Stand zurueck und
  loescht die Eingabe.

Pruefung: Bausteintest. Mit dem abgeleiteten Signal wird er rot.

**6. Gib dem Formular eines anderen Datensatzes eine neue Instanz.** Sonst wird der Text der ersten Bestellung zur
zweiten gespeichert.

```tsx
// keyed: another order gets a new form, or the text typed for the first would be saved to it.
export function AddressArea(props: { readonly id: OrderId }) {
    return <Show when={props.id} keyed>{id => <AddressOfOrder id={id} />}</Show>;
}
```

Pruefung: Test nach `ui-forms` 5.

**7. Setz einen Effekt nur fuer die Welt ausserhalb von Solid ein, etwa `document` oder einen Strom.** Der erste Teil
liest, der zweite wirkt. Was sich aus anderem ergibt, ist eine Funktion oder ein `createMemo`.

```tsx
    createEffect(() => String(context.globals['theme']), theme => {
        document.documentElement.lang = 'de';
        document.documentElement.style.colorScheme = theme;
    });
```

Pruefung: Linter mit `solid/no-single-arg-create-effect` und `solid/no-write-in-pure-computation`, sonst Review.

**8. Bau einen Dialog aus UI SDK und lass ihn von aussen oeffnen.** `content` ist `undefined`, solange niemand fragt. So
zeigt der Katalog den offenen Dialog ohne Klick.

```tsx
export function CancelDialog(props: CancelDialogProps) {
    const close = (open: boolean): void => {
        if (!open && props.content?.state.kind !== 'sending') {
            props.onAction({ type: 'close' });
        }
    };
    return (
        <AlertDialog open={props.content !== undefined} onOpenChange={close}>
            <AlertDialogBackdrop />
            <AlertDialogContent finalFocus={props.focusAfter ?? 'trigger'}>
                <Show when={props.content}>
                    {content => (
                        <Question
                            content={content()}
                            onConfirm={() => props.onAction({ type: 'confirm' })}
                        />
                    )}
                </Show>
            </AlertDialogContent>
        </AlertDialog>
    );
}
```

- Eine Rueckfrage ist `AlertDialog`: Der Fokus beginnt auf „Abbrechen“, ein Klick daneben schliesst nicht.
- `onOpenChange` meldet auch Escape. Waehrend des Sendens geht nichts zu. Sind dann beide Knoepfe gesperrt, legt UI SDK
  den Fokus auf den Dialog.
- Nach „Abbrechen“ geht der Fokus zurueck auf den Knopf (`'trigger'`). Nach dem Stornieren gibt es ihn gleich nicht
  mehr, dann reicht der Container die Ueberschrift als `focusAfter` hinein.
- „Abbrechen“ ist `AlertDialogClose`. „Stornieren“ ist ein gewoehnlicher Knopf: Der Container schliesst erst nach der
  Antwort, und eine Ablehnung bleibt im Dialog stehen.

Pruefung: Bausteintest fuer Escape, Rueckkehr des Fokus und Senden. Ob Tab im Dialog bleibt und die Seite dahinter ruht,
zeigt nur ein Browser.

**9. Nimm fuer einen Link in einer View [`PlainLink`](../templates/src/shared/plain-link/PlainLink.tsx).** Der `Link`
des Routers braucht im Katalog einen Router.

```tsx
            <PlainLink href={props.content.href} onFollow={() => props.onAction({ type: 'open' })}>
                {props.content.title}
            </PlainLink>
```

`href` ist `orderPath(order.id)` aus `model.ts`. Auf „open“ navigiert der Container.
Pruefung: Test gegen das echte Backend: Der Klick fuehrt zur Adresse aus `href`, mit Strg bleibt die Seite.

**10. Gib der Ueberschrift eine Ref und setz den Fokus dorthin, wenn der ausloesende Knopf verschwindet.**

```tsx
export function OrdersPage(props: OrdersPageProps) {
    return (
        <>
            <h1 ref={title => props.titleRef?.(title)} tabindex={-1}>Bestellungen</h1>
            <p role="status">{statusOf(props.state)}</p>
            <p role="alert">{errorOf(props.state)}</p>
            <Orders state={props.state} onAction={props.onAction} />
        </>
    );
}
```

- Der Container haelt `const [title, setTitle] = createSignal<HTMLHeadingElement | undefined>(undefined)` und reicht
  `titleRef={setTitle}` hinein. „Erneut versuchen“ ruft `title()?.focus()`, denn der Knopf verschwindet, sobald „Laedt“
  erscheint.
- Nach einem Seitenwechsel setzt [`focus-title.ts`](../templates/src/focus-title.ts) den Fokus auf das `<h1>`. Der
  Aufbau des Routers ruft `focusTitle(router)` einmal auf.
- Das `<h1 tabindex={-1}>` steht schon da, waehrend der Bereich noch laedt. Bei der Bestellung steht es deshalb in der
  Route ueber dem Container.
- Verschwindet mit dem Knopf das ganze Formular, etwa nach 403, ruft der Container `focusHeading()` aus derselben Datei.
- `preventScroll` laesst beim Zurueck die Scrollposition stehen, die der Browser wiederherstellt.

Pruefung: Test mit `document.activeElement` nach `ui-look` 18 und 19. `happy-dom` laesst den Fokus auf einem Knopf mit
`disabled`, der Browser nicht. Pruef im Test deshalb `matches(':disabled')`.

**11. Bau einen Grundbaustein (`ui-building` 9) mit einfachen Props und `children: JSX.Element`.** Beispiele sind
`PlainLink` aus Regel 9 und `Button` aus `ui-building`.

- Schreib `aria-disabled={props.isLocked ? 'true' : 'false'}`. Aus einem Boolean macht Solid ein leeres Attribut, und
  das heisst fuer Vorleseprogramme „nicht gesperrt“. Der Compiler meldet es.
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

**13. Bau eine Auswahl mit Suche (`ui-fields` 5) aus `Select` mit `SelectInput` von UI SDK.** So sieht ein
`CountryField` innen aus:

```tsx
        <Select
            items={items()}
            filter={(country, query) => isFoundBy(
                query,
                country.label,
                country.value,
            )}
            value={props.value ?? null}
            onValueChange={code => props.onChange(typeof code === 'string' ? code : undefined)}
        >
            <SelectLabel>{props.label}</SelectLabel>
            <SelectTrigger><SelectValue placeholder="Bitte wählen" /></SelectTrigger>
            <SelectClear aria-label={`${props.label} leeren`}>×</SelectClear>
            <SelectContent>
                <SelectInput aria-label={`${props.label} suchen`} />
                <SelectEmpty>Keine Treffer</SelectEmpty>
                <SelectList>
                    <For each={props.countries} keyed={country => country.code}>
                        {country => (
                            <SelectItem value={country().code} label={country().name}>
                                <img src={`/flags/${country().code}.svg`} alt="" width={24} height={16} />
                                {country().name}
                            </SelectItem>
                        )}
                    </For>
                </SelectList>
            </SelectContent>
        </Select>
```

- `items()` gibt `value` und `label` je Land. So steht der Name schon da, bevor die Liste einmal offen war.
- `filter` mit `isFoundBy` aus dem Skill `typescript`: Die eingebaute Suche findet mit „strassen“ kein „Straßen“.
- Suche auf dem Server (`ui-fields` 6): `filter={false}`, und `itemToLabel` nennt den Namen des gewaehlten Werts, auch
  wenn er kein Treffer ist. Die Treffer kommen aus der Abfrage im Container, nicht aus `useAsyncOptions`: Es haelt
  Daten neben dem Query-Cache.
- `DatePicker` liest Getipptes und hat einen Kalender. Der Wochentag steht als Text daneben.
- `FileInput` nimmt abgelegte, eingefuegte und gewaehlte Dateien und prueft `accept` und `maxSize`. Hochladen ist deine
  Sache.
- Fuer Geld nimm ein Textfeld, nicht `NumberInput`, siehe `fields` 2 im Skill `typescript`.

Pruefung: Im Browser nur mit der Tastatur suchen, waehlen, abbrechen und leeren.
