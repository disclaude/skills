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
        if (data.kind === 'denied') {
            return { kind: 'error', message: DENIED };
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
- 401 und 403 sind eine Antwort, kein Fehler: `queryFn` gibt `{ kind: 'denied' }` zurueck. Nur so verschwindet der alte
  Stand.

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
        mutationFn: ({ run, body }: Attempt) => run(props.id, body),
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
    const hasEdit = isEdited && stored.data?.kind === 'read';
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
