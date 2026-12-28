# Daten

**1. Exportier den Schluesselanfang aus `queries.ts`.**

```ts
/** Starts the key of everything about orders. Invalidating it reloads all of it. */
export const ordersKey = ['orders'] as const;

export const ordersQuery = (page: number) =>
    queryOptions({
        queryKey: [...ordersKey, 'list', page],
        queryFn: (): Promise<Answer<readonly Order[]>> =>
            read(`/api/orders?page=${String(page)}`, body => ordersSchema.parse(body)),
    });
```

Eigene Hooks wie `useOrdersQuery` brauchst du nicht: `useQuery(ordersQuery(page))` steht im Container.
Pruefung: Linter, `queryKey` ausserhalb von `queries.ts` ist rot.

**2. Berechne den Zustand der Seite im Rumpf des Containers, mit der Zeit des letzten Lesens.**

```tsx
        const hasOldRows = shown.data?.kind === 'read' && shown.data.value.length > 0;
        const isTurning = orders.data === undefined && hasOldRows;
        const { data, dataUpdatedAt } = isTurning ? shown : orders;
        if (data === undefined) {
            return orders.isError ? { kind: 'error', message: FAILED } : { kind: 'loading' };
        }
        if (data.kind !== 'read') {
            return { kind: 'error', message: data.kind === 'denied' ? DENIED : SIGNED_OUT };
        }
        const readAt = new Date(dataUpdatedAt);
        return toOrdersPage(
            data.value,
            readAt,
            {
                staleSince: orders.isRefetchError ? readAt : undefined,
                isTurning,
                turnError: orders.isLoadingError ? FAILED : undefined,
            },
        );
```

- `new Date()` beim Zeichnen ist unrein. `dataUpdatedAt` erneuert sich bei jedem Lesen, auch bei gleichen Daten.
- Ohne neues Lesen altert „vor 5 Minuten“ nicht. Verlangt ein Projekt das, setz `refetchInterval` oder halt die Zeit im
  Container als Zustand, den `setInterval` erneuert.
- `isRefetchError` heisst: Der letzte Stand steht noch da.
- Ein laufendes Neulesen haelt hier nichts auf. In Solid haengt daran alles, was mit den Daten zusammen berechnet wird.
- 401 und 403 sind eine Antwort, kein Fehler: `queryFn` gibt `{ kind: 'signed-out' }` und `{ kind: 'denied' }` zurueck.
  Nur so verschwindet der alte Stand.

`shown` ist die Seite, die beim Blaettern stehen bleibt. Der Container merkt sich ihre Nummer, nicht ihre Daten:

```tsx
    const orders = useQuery(ordersQuery(props.page));
    // Stays on screen until the page in the address is there. Only read, never fetched again.
    const [shownPage, setShownPage] = useState(props.page);
    const shown = useQuery({ ...ordersQuery(shownPage), enabled: false });
    if (orders.data !== undefined && shownPage !== props.page) {
        setShownPage(props.page);
    }
```

`placeholderData` und `keepPreviousData` reichen nicht: Sie gelten nur, solange gelesen wird. Scheitert das Blaettern,
ist `isPlaceholderData` false und `data` leer. Die alten Zeilen sind dann weg statt gesperrt (`ui-data` 12). Ausserdem
ist `dataUpdatedAt` dabei `0`, also 1970. Solid braucht die zweite Abfrage nicht.
Eine leere Liste zaehlt nicht als alte Seite, dafuer sorgt `length > 0`. Sonst stuende nach einem gescheiterten Wechsel
„Noch keine Bestellungen“ da statt des Fehlers.
Pruefung: Linter, `new Date()` ohne Argument und `Date.now()` sind auch im Container rot. Tests nach `ui-data` 12, auch
von einer leeren Seite aus.

**3. Leite den Zustand des Speicherns aus einem `useMutation` ab und schreib jede Antwort in den Cache.** Speichern und
Neulesen nach einem Konflikt teilen es sich, `run` ist `saveAddress` oder `readAfterConflict` aus `saving` 3 im Skill
`typescript`.

```tsx
        mutationFn: ({ run, body }: Attempt) =>
            sendAsPerson(queryClient, () => run(props.id, body)),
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
- `sendAsPerson` faengt 401 ab, siehe Regel 11. `signed-out` kommt deshalb nie in `onSuccess` an.
- Bei `denied` liest niemand neu.
- Konflikt und `isUnread` liegen in eigenem Zustand, nicht in `save.data`: Das ist beim naechsten Versuch leer, und die
  Meldung waere weg (`ui-forms` 12).
- „Erneut versuchen“ nimmt den Text aus der gemeldeten Aktion, nicht `save.variables`.
- `loadAddress` ist dieselbe Funktion wie in `addressQuery`.

Ruf im Handler `save.mutate(…)`, nicht `mutateAsync`. Der Fehler steht dann in `save.isError`, statt als Promise
verloren zu gehen.
Pruefung: Linter mit `no-misused-promises`. Tests nach `ui-forms` 12 bis 14 und `saving` 3.

**4. Lies die Adresse in der Route und gib dem Container fertige Werte.** Um jeden Bereich liegt ein `CatchBoundary`.

```tsx
// The router has read ?page=2 as a number already. Page 1 is the default and falls away.
const searchSchema = z.object({ page: z.int().min(2).optional().catch(undefined) });

export const Route = createFileRoute('/orders/')({
    validateSearch: searchSchema,
    component: Orders,
});

function Orders() {
    const { page = 1 } = Route.useSearch();
    return (
        <CatchBoundary getResetKey={() => page} errorComponent={AreaFailed}>
            <OrdersArea page={page} />
        </CatchBoundary>
    );
}
```

- Ein Text-Schema wie in `boundary` 6 im Skill `typescript` passt hier nicht: Es liest immer Seite 1.
- `getResetKey` baut den Bereich neu, sobald sich der Wert aendert. `AreaFailed` bekommt `reset` fuer „Erneut
  versuchen“.
- Eine Kennung aus dem Pfad liest `params: { parse: ({ orderId }) => ({ orderId: orderIdSchema.parse(orderId) }) }`.

Pruefung: Test gegen das echte Backend mit `?page=abc`. Zu jedem Container nennt das Review seine Grenze.

**5. Mach dem Router deine Adressen bekannt, sonst prueft der Compiler keine.** Das steht einmal in `src/router.ts`:

```ts
declare module '@tanstack/react-router' {
    interface Register {
        readonly router: ReturnType<typeof createShopRouter>;
    }
}
```

Beispiel: `navigate({ to: '/orders/$orderId', params: { orderId: action.id } })`, nie eine zusammengesetzte
Zeichenkette.
Pruefung: Der Compiler, eine falsche Adresse ist TS2820.

**6. Sperr das Verlassen im Container, solange das Formular eine Aenderung meldet.** Die Frage ist ein eigener Dialog,
nicht `window.confirm`.

```tsx
    const [isEdited, setIsEdited] = useState(false);
    // Without a form, after 403, there is nothing left to lose.
    const hasEdit = isEdited && stored.data?.kind !== 'denied';
    const leaving = useBlocker({
        shouldBlockFn: () => hasEdit,
        enableBeforeUnload: hasEdit,
        withResolver: true,
    });
```

```tsx
            <LeaveDialog
                content={leaving.status === 'blocked' ? LEAVE : undefined}
                onAction={({ type }) => type === 'leave' ? leaving.proceed?.() : leaving.reset?.()}
            />
```

- `edit` setzt `isEdited`, `discard` und `saved` nehmen es zurueck. Ein Konflikt laesst es stehen.
- `enableBeforeUnload` fragt auch beim Schliessen des Fensters, mit dem Text des Browsers. Ohne Angabe ist es immer an.
- `createMemoryHistory` sperrt `history.back()` nicht. Im Test verlaesst du die Seite mit `push`.

Pruefung: Tests nach `ui-forms` 18. Zurueck und Schliessen zeigt nur ein Browser.

**7. Vergleich die Version einmal, mit `structuralSharing: newest` an `addressQuery`.** `newest` steht in `version.ts`,
siehe `saving` 1 im Skill `typescript`. Query ruft es bei jeder gelesenen Antwort und bei jedem `setQueryData` auf.

Fuer Listen reicht `invalidateQueries`, es bricht ein laufendes Lesen ab, auch das der Adresse. Mit
`cancelRefetch: false` bliebe die stornierte Bestellung offen. Schreibst du selbst in eine Liste, ruf vorher
`await queryClient.cancelQueries(…)`.
Pruefung: Zwei Tests nach `ui-data` 13. Ohne `newest` ist das spaete Speichern rot, ohne Abbruch das spaete Lesen.

**8. Bau den `QueryClient` in [`query-client.ts`](../templates/src/query-client.ts).**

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
- Seine beiden Caches rufen `signOut` auf, sobald eine Antwort 401 meldet, siehe Regel 11.

Pruefung: Ein Test mit `onlineManager.setOnline(false)`, einer mit einem Server, der nie antwortet, siehe
[checks](checks.md).

**9. Halt die eigenen Aenderungen im Zustand des Containers und heb damit die Version.** Beim Speichern steht
`version: afterOwnChanges(action.version, ownChanges)`, siehe `saving` 2 im Skill `typescript`.
Pruefung: wie dort.

**10. Gib einem neuen Datensatz seine Kennung mit `useState(nextId)`, nie im Rumpf.** Der Rumpf laeuft hier bei jeder
Aenderung, in Solid nur einmal, und ergaebe je Lauf eine andere: Nach einer verlorenen Antwort gaebe es zwei
Bestellungen. `nextId` ruft `newId` auf, siehe `saving` 4 im Skill `typescript`. Nach dem Erfolg folgt
`setId(nextId())`.
Pruefung: Test nach `ui-forms` 10, der danach eine zweite Bestellung anlegt.

**11. Behalt bei 401 nur den Entwurf und raeum den Cache (`ui-forms` 21).** Beides steht in
[`session/queries.ts`](../templates/src/session/queries.ts). `signOut` ersetzt jede Antwort im Cache durch `signed-out`
und bricht laufende Abfragen ab. `sendAsPerson` laesst das Speichern auf dieselbe Person warten und sendet dann noch
einmal.

```tsx
    const content = stored.data?.kind === 'read'
        ? toAddressForm(stored.data.value, { save: toState(), conflict, isUnread })
        // The text typed so far waits for its owner. Without any, nothing is left to show.
        : hasEdit && stored.data?.kind === 'signed-out' ? SIGNED_OUT_FORM : undefined;
```

`SIGNED_OUT_FORM` steht in `model.ts`: leere Adresse, kein Konflikt, `isSignedOut: true`. Der Katalog zeigt es als
eigenes Bild. Das Formular bleibt dieselbe Instanz, ist gesperrt und zeigt nur Getipptes:

```tsx
    // Signed out, only typed text may show. What still equals the server's stays hidden.
    const textOf = (field: keyof Address): string =>
        content.isSignedOut && shown.address[field] === shown.begun[field]
            ? ''
            : shown.address[field];
```

Um alle Routen liegt `SessionArea`. Sie liest `sessionQuery`, merkt sich die erste Person und zeigt bei `signed-out` den
Dialog zur Anmeldung. Danach liest sie zuerst nur `sessionQuery` neu. Erst bei derselben Person folgt
`invalidateQueries()` fuer alles andere, sonst stuenden fremde Daten neben dem Text.

```tsx
    if (now !== undefined && person !== undefined && now !== person) {
        return <Reload />;
    }
```

- `Reload` ruft in einem Effekt `window.location.reload()` auf. Die Seite ist dann schon weg und mit ihr die Sperre aus
  `useBlocker`, also fragt der Browser nicht nach.
- Nur Formulare nutzen `sendAsPerson`. Beim Stornieren ruft der `MutationCache` `signOut` auf, wiederholt wird nichts.

Pruefung: Tests nach `ui-forms` 21. Ohne den Vergleich in `untilBack` speichert der Test mit der zweiten Person den Text
der ersten. Dass niemand nachfragt, zeigt nur ein Browser.

**12. Lass Query beim Zurueckkehren neu lesen und setz `refetchInterval` nur nach `ui-data` 15.**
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

- An `paymentQuery` steht `refetchInterval: ({ state }) => looksAgain(state) && EVERY_MS`.
- Ob „Noch einmal nachsehen“ dran ist, sagt `looksAgain` mit `queryClient.getQueryState(…)`.

Pruefung: Ein Test setzt `document.visibilityState`, loest `visibilitychange` aus und zaehlt die Anfragen am Server.

**13. Zeig den Hinweis auf eine neue Version in einem eigenen Bereich neben den Routen (`ui-data` 16).**

```tsx
export function VersionArea(props: { readonly page: string }) {
    const [backend, setBackend] = useState(props.page);
    useEffect(() => onVersion(setBackend), []);
```

Er zeigt „Neue Version verfügbar“, wenn `isNewer(backend, props.page)` aus `wire/app-version.ts` im Skill `typescript`
gilt. Die eigene Version kommt aus dem Bau: `VITE_APP_VERSION=1.9.0 vite build`, gelesen mit
`String(import.meta.env['VITE_APP_VERSION'])`. Fehlt sie, etwa beim Entwickeln, erscheint kein Hinweis.
Pruefung: Test mit einem Server, der erst eine neuere und dann eine aeltere Version nennt.
