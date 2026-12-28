# Daten

**1. Exportier den Schluesselanfang und kopier jede Antwort einmal in `queries.ts`.**

```ts
// Without a copy the store of Solid keeps showing the answer of another key after a way back.
const fresh = <T>(answer: T): T => structuredClone(answer);

/** Starts the key of everything about orders. Invalidating it reloads all of it. */
export const ordersKey = ['orders'] as const;

export const ordersQuery = (page: number) =>
    queryOptions({
        queryKey: [...ordersKey, 'list', page],
        queryFn: (): Promise<Answer<readonly Order[]>> =>
            read(`/api/orders?page=${String(page)}`, body => ordersSchema.parse(body)),
        select: fresh,
    });
```

Ohne `select: fresh` zeigt Seite 1 → Seite 2 → Seite 1 weiter die Zeilen von Seite 2, obwohl der Cache stimmt. Enthaelt
die Antwort ein `Date`, behebt es das naechste Neuladen, sonst bleibt es so.
Pruefung: Linter, `queryOptions` ohne `select` ist rot. Ein Test blaettert vor und zurueck und stoert dabei das zweite
Lesen mit `unavailable`, sonst verdeckt das Neuladen den Fehler.

**2. Kopier Query-Daten sonst nirgends.** `query.data` ist ein Store: Ein neuer Stand aendert dasselbe Objekt an Ort und
Stelle. Wer eine Zeile daraus aufhebt, sieht sie sich aendern. Die Uebersetzung in `model.ts` baut neue Werte, die
bleiben.

| Du brauchst | Nimm | Nicht |
|---|---|---|
| Inhalt fuer die View | `toOrderRow(order, now)` | die Zeile aus `query.data` |
| Beginn einer Eingabe | getippter Text und Version, siehe Regel 5 in [components](components.md) | eine Kopie des Datensatzes |
| Letzter Stand nach einem Fehler | `query.data`, es bleibt stehen | ein eigenes Signal |
| Das rohe Objekt, etwa in Regel 3 | `snapshot(query.data)` | `structuredClone`, es wirft. JSON macht aus `Date` einen Text. |

Reich in `model.ts` kein Objekt der Antwort weiter. `{ items: order.items }` bleibt mit dem Store verbunden.
Pruefung: Review. `JSON.parse(JSON.stringify(…))` und ein Signal mit `query.data` sind Befunde.

**3. Lies `query.data` im Container nur in `createDeferred`, und berechne dort auch den Zustand der Seite.** Laeuft ein
Lesen, haelt Solid alles zurueck, was zusammen mit `query.data` berechnet wird, bis die Antwort da ist. In React gibt es
das nicht. `createDeferred` behaelt so lange seinen letzten Wert, und der Rest geht weiter.
Beispiel: Die Liste liest gerade neu, da drueckst du „Stornieren“. Mit `createMemo` erscheint die Rueckfrage erst nach
der Antwort, im schlimmsten Fall nach acht Sekunden. Genauso verspaeten sich „sendet“ und die Fehler im Formular.

```tsx
    const state = createDeferred((previous?: OrdersPageState): OrdersPageState => {
        if (orders.isPending || orders.isLoadingError) {
            const message = orders.isPending ? undefined : FAILED;
            if (previous?.kind === 'filled') {
                // Until the next page is there, keep the old rows with the texts they had.
                return { ...previous, isTurning: true, turnError: message };
            }
            return message === undefined ? { kind: 'loading' } : { kind: 'error', message };
        }
        const answer = orders.data;
        if (answer.kind !== 'read') {
            return { kind: 'error', message: answer.kind === 'denied' ? DENIED : SIGNED_OUT };
        }
        const readAt = new Date(orders.dataUpdatedAt);
        return toOrdersPage(
            answer.value,
            readAt,
            {
                staleSince: orders.isRefetchError ? readAt : undefined,
                isTurning: false,
                turnError: undefined,
            },
        );
    });
```

Brauchst du die Antwort neben eigenem Zustand, trenn beides. Der eigene Zustand kommt erst im `createMemo` dazu:

```tsx
    // Read on its own: a reading under way would hold back everything computed beside it.
    const answer = createDeferred(() => {
        if (stored.isPending || stored.isLoadingError) {
            return undefined;
        }
        // Read first, snapshot alone follows no change.
        const { kind } = stored.data;
        return kind === 'read' ? { kind, value: snapshot(stored.data.value) } : { kind };
    });
    const content = createMemo(() => {
        const known = answer();
        if (known?.kind === 'read') {
            return toAddressForm(known.value, {
                save: saveState(),
                conflict: conflict(),
                isUnread: isUnread(),
            });
        }
        // The text typed so far waits for its owner. Without any, nothing is left to show.
        return isEdited() && known?.kind === 'signed-out' ? SIGNED_OUT_FORM : undefined;
    });
```

- `snapshot` gehoert dazu. Ohne es liest das `createMemo` weiter im Store, und alles haengt wieder.
- `SIGNED_OUT_FORM` steht nach 401 da, siehe Regel 10.
- Frag erst `isPending` und `isLoadingError`, dann `data`. Zu frueh gelesen haelt `data` den Bereich an oder wirft.
- `dataUpdatedAt` ist die Zeit des letzten Lesens. Mit `new Date()` bleibt der Text stehen, wenn ein neues Lesen
  dieselben Daten bringt: Dann hat sich nichts geaendert, wovon die Berechnung abhaengt.
- Ohne neues Lesen altert „vor 5 Minuten“ nicht. Verlangt ein Projekt das, setz `refetchInterval` oder halt die Zeit im
  Container als Signal, das `setInterval` erneuert.
- `previous` ist der letzte Wert. So bleibt die alte Seite beim Blaettern mit ihren Zeiten stehen, gesperrt auch nach
  einem Fehler (`ui-data` 12). Nur `filled` zaehlt: Nach einer leeren Liste stehen „Laedt“ oder der Fehler da.
- `keepPreviousData` geht hier nicht: Query 6 ruft `placeholderData` ohne die alten Daten auf.
- Nimm fuer den Hinweis nicht `isPending(() => orders.data)` aus `solid-js`. Es meldet auch jedes Neuladen im
  Hintergrund.
- `isRefetchError` heisst: Der letzte Stand steht noch da.
- 401 und 403 sind eine Antwort, kein Fehler: `queryFn` gibt `{ kind: 'signed-out' }` und `{ kind: 'denied' }` zurueck.
  Nur so verschwindet der alte Stand.

Pruefung: Tests nach `ui-data` 12 und 13, auch von einer leeren Seite aus. Einer haelt das Lesen zurueck und storniert,
einer haelt es zurueck und speichert. Mit `createMemo` sind beide rot.

**4. Leite den Zustand des Speicherns aus `useMutation` ab und schreib die Antwort in den Cache.**

```tsx
    const saveState = (): SaveState => {
        if (save.isPending || dropOff.isPending) {
            return { kind: 'sending' };
        }
        if (save.isError) {
            return rejected(UNSAVED);
        }
        if (dropOff.isError) {
            return rejected(UNCHANGED);
        }
        return save.data === undefined ? { kind: 'editing' } : toSaveState(save.data);
    };
```

Speichern und Neulesen nach einem Konflikt teilen sich ein `useMutation`, `run` ist `saveAddress` oder
`readAfterConflict` aus `saving` 3 im Skill `typescript`:

```tsx
        mutationFn: ({ run, body }: Attempt) => {
            const id = props.id;
            return sendAsPerson(queryClient, () => run(id, body));
        },
        onSuccess: answer => {
            switch (answer.kind) {
                case 'saved':
                    keep(answer.address);
                    setIsEdited(false);
                    setIsUnread(false);
                    break;
                case 'conflict':
                    keep(answer.current);
                    setConflict(answer.current);
                    setIsUnread(false);
                    break;
                case 'conflict-unread':
                    setIsUnread(true);
                    break;
                case 'denied':
                    // The form goes away, and with it the button that has the focus.
                    focusHeading();
                    show(answer);
                    break;
                case 'rejected':
                    // Only a reading that is denied too takes form and text away.
                    void readAnew();
                    break;
            }
        },
```

- `show` ruft `setQueryData`, `readAnew` ruft `invalidateQueries({ queryKey: ordersKey })`, `keep` beides. Ergibt das
  Neulesen `denied`, setzt `readAnew` den Fokus auf die Ueberschrift.
- `sendAsPerson` faengt 401 ab, siehe Regel 10. `signed-out` kommt deshalb nie in `onSuccess` an.
- Bei `denied` liest niemand neu: Solid zeigte den alten Stand sonst weiter, bis die Antwort da ist.
- Konflikt und `isUnread` liegen in eigenen Signalen, nicht in `save.data`: Das ist beim naechsten Versuch leer, und die
  Meldung waere weg (`ui-forms` 12).
- „Erneut versuchen“ nimmt den Text aus der gemeldeten Aktion, nicht `save.variables`.
- `loadAddress` ist dieselbe Funktion wie in `addressQuery`.

`mutateAsync` gibt es nicht mehr, `mutate` gibt das Promise zurueck.
Pruefung: Tests nach `ui-forms` 12 bis 14 und `saving` 3.

**5. Gib `useBlocker` die Funktion `hasEdit`, nicht ihren Wert.** Er liest `enableBeforeUnload` nur einmal. Mit
`hasEdit()` fragt der Browser beim Schliessen des Fensters nie nach.

```tsx
    const [isEdited, setIsEdited] = createSignal(false);
    // Without a form, after 403, there is nothing left to lose.
    const hasEdit = (): boolean => isEdited() && answer()?.kind !== 'denied';
    const leaving = useBlocker({
        shouldBlockFn: () => hasEdit(),
        // The function itself: the router asks it when the window closes.
        enableBeforeUnload: hasEdit,
        withResolver: true,
    });
```

`leaving` ist selbst eine Funktion: `leaving().status === 'blocked'` oeffnet den Dialog, `proceed` und `reset`
antworten. `createMemoryHistory` sperrt `history.back()` nicht, im Test verlaesst du die Seite mit `push`.
Pruefung: Linter mit `solid/reactivity`. Tests nach `ui-forms` 18, Zurueck und Schliessen zeigt nur ein Browser.

**6. Vergleich die Version einmal, mit `structuralSharing: newest` an `addressQuery`.** `newest` steht in `version.ts`,
siehe `saving` 1 im Skill `typescript`. Query ruft es bei jeder gelesenen Antwort und bei jedem `setQueryData` auf.

Fuer Listen reicht `invalidateQueries`, es bricht ein laufendes Lesen ab, auch das der Adresse. Mit
`cancelRefetch: false` bliebe die stornierte Bestellung offen. Schreibst du selbst in eine Liste, ruf vorher
`await queryClient.cancelQueries(…)`.
Pruefung: Zwei Tests nach `ui-data` 13. Ohne `newest` ist das spaete Speichern rot, ohne Abbruch das spaete Lesen.
Anders als in React zeigt die Seite den falschen Stand erst nach dem Neulesen. Der Test liest deshalb nach dem Speichern
noch einmal, bevor er hinsieht.

**7. Bau den `QueryClient` in [`query-client.ts`](../templates/src/query-client.ts).**

```ts
        defaultOptions: {
            queries: { networkMode: 'always', refetchOnReconnect: true, retry: false },
            mutations: { networkMode: 'always' },
        },
```

- Ohne `networkMode: 'always'` haelt Query einen Abruf ohne Netz an, und die Seite zeigt weiter „Laedt“. Das Speichern
  haengt genauso.
- `networkMode: 'always'` schaltet das neue Lesen bei wiederkehrendem Netz ab, `refetchOnReconnect` holt es zurueck.
- Drei Wiederholungen dauern sieben Sekunden, dazu kommt je Versuch das Zeitlimit. „Erneut versuchen“ steht auf der
  Seite.
- Seine beiden Caches rufen `signOut` auf, sobald eine Antwort 401 meldet, siehe Regel 10.

Pruefung: Ein Test mit `onlineManager.setOnline(false)`, einer mit einem Server, der nie antwortet, siehe
[checks](checks.md).

**8. Halt die eigenen Aenderungen im Zustand des Containers und heb damit die Version.** Beim Speichern steht
`version: afterOwnChanges(action.version, ownChanges())`, siehe `saving` 2 im Skill `typescript`.
Pruefung: wie dort.

**9. Gib einem neuen Datensatz seine Kennung mit `createSignal(nextId())`.** Der Rumpf laeuft einmal, deshalb gilt sie
fuer alle Versuche. In React waere sie im Rumpf falsch. `nextId` ruft `newId` auf, siehe `saving` 4 im Skill
`typescript`. Nach dem Erfolg folgt `setId(nextId())`. In `mutationFn` erzeugt, ergaebe jeder Versuch eine neue
Bestellung.
Pruefung: Test nach `ui-forms` 10, der danach eine zweite Bestellung anlegt.

**10. Behalt bei 401 nur den Entwurf und raeum den Cache (`ui-forms` 21).** Beides steht in
[`session/queries.ts`](../templates/src/session/queries.ts). `signOut` ersetzt jede Antwort im Cache durch `signed-out`
und bricht laufende Abfragen ab. `sendAsPerson` laesst das Speichern auf dieselbe Person warten und sendet dann noch
einmal. Den Inhalt des Formulars berechnet Regel 3, gezeichnet wird es so:

```tsx
                {/* A child that is a function was drawn anew on signing out, without the text. */}
                <Match when={content() !== undefined}>
                    <AddressForm content={content() ?? SIGNED_OUT_FORM} onAction={onAction} />
                </Match>
```

Mit `<Match when={content()}>` und `{shown => …}` entstand das Formular in Solid 2.0.6 beim Abmelden neu, und der
getippte Text war weg. Ein Boolean in `when` und ein Kind ohne Funktion lassen es stehen, ebenso mit `<Show>`.
`SIGNED_OUT_FORM` steht in `model.ts`: leere Adresse, kein Konflikt, `isSignedOut: true`. Der Katalog zeigt es als
eigenes Bild. Das Formular ist dann gesperrt und zeigt nur Getipptes:

```tsx
    // Signed out, only typed text may show. What still equals the server's stays hidden.
    const textOf = (field: keyof Address): string => {
        const { address, begun } = shown();
        const isHidden = props.content.isSignedOut && address[field] === begun[field];
        return isHidden ? '' : address[field];
    };
```

Um alle Routen liegt `SessionArea`. Sie liest `sessionQuery` in `createDeferred`, merkt sich die erste Person und zeigt
bei `signed-out` den Dialog zur Anmeldung. Danach liest sie zuerst nur `sessionQuery` neu. Erst bei derselben Person
folgt `invalidateQueries()` fuer alles andere, sonst stuenden fremde Daten neben dem Text.

```tsx
        <Show when={!isOther()} fallback={<Reload />}>
            <Show when={person() !== undefined}>{props.children}</Show>
```

- `Reload` ruft in `onSettled` `window.location.reload()` auf. Die Seite soll dann schon weg sein und mit ihr die Sperre
  aus `useBlocker`, damit der Browser nicht nachfragt. In React ist das im Browser geprueft, hier nicht.
- Nur Formulare nutzen `sendAsPerson`. Beim Stornieren ruft der `MutationCache` `signOut` auf, wiederholt wird nichts.

Pruefung: Tests nach `ui-forms` 21. Ohne den Vergleich in `untilBack` speichert der Test mit der zweiten Person den Text
der ersten.

**11. Lass Query beim Zurueckkehren neu lesen und setz `refetchInterval` nur nach `ui-data` 15.**
`refetchOnWindowFocus` ist an und folgt `visibilitychange`, aber nur bei veralteten Daten. Setz deshalb kein
`staleTime`. `refetchInterval` ruht im verdeckten Tab, solange `refetchIntervalInBackground` fehlt.

```ts
const EVERY_MS = 3_000;
const MOST_LOOKS = 40;

/** Counts looks, not time: a hidden tab does not look, so it does not use them up. */
export const looksAgain = (state: QueryState<Answer<Payment>>): boolean =>
    state.data?.kind === 'read' && state.data.value.state === 'pending'
    && state.dataUpdateCount + state.errorUpdateCount < MOST_LOOKS;
```

- An `paymentQuery` steht `refetchInterval: ({ state }) => looksAgain(state) && EVERY_MS`, dazu `select` aus Regel 1.
- Ob „Noch einmal nachsehen“ dran ist, sagt `looksAgain` mit `queryClient.getQueryState(…)`.

Pruefung: Ein Test setzt `document.visibilityState`, loest `visibilitychange` aus und zaehlt die Anfragen am Server.

**12. Zeig den Hinweis auf eine neue Version in einem eigenen Bereich neben den Routen (`ui-data` 16).**

```tsx
export function VersionArea(props: { readonly page: string }) {
    const [backend, setBackend] = createSignal('');
    onCleanup(onVersion(setBackend));
```

Er zeigt „Neue Version verfügbar“, wenn `isNewer(backend(), props.page)` aus `wire/app-version.ts` im Skill `typescript`
gilt. Die eigene Version kommt aus dem Bau: `VITE_APP_VERSION=1.9.0 vite build`, gelesen mit
`String(import.meta.env['VITE_APP_VERSION'])`. Fehlt sie, etwa beim Entwickeln, erscheint kein Hinweis.
Pruefung: Test mit einem Server, der erst eine neuere und dann eine aeltere Version nennt.
