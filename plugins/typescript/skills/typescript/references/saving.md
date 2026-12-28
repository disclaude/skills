# Speichern

So setzt TypeScript `ui-data` 13 sowie `ui-forms` 4, 10, 13, 14 und 21 aus `software-engineering` um. Die Helfer kennen
kein Framework. Wie der Container sie nutzt, zeigt der Skill `react` oder `solid`.

**1. Lass eine spaete Antwort nie einen neueren Stand ersetzen.** `newest` steht in
[`version.ts`](../templates/src/wire/version.ts), Query ruft es ueber `structuralSharing` auf.

```ts
/** A late answer never replaces a newer state, whether it comes from reading or saving. */
export const newest = (known: unknown, next: unknown): unknown =>
    (versionOf(known) ?? 0) > (versionOf(next) ?? Infinity) ? known : next;
```

Die Version liest es unter `value`, denn der Cache haelt `{ kind: 'read', value }`. Eine Antwort ohne Version, etwa
`denied` oder `signed-out`, gilt immer.
Pruefung: [`version.test.ts`](../templates/src/wire/version.test.ts), dazu je ein Test fuer spaetes Speichern und
spaetes Lesen.

**2. Zaehl die eigenen Aenderungen mit, damit sie kein Konflikt sind.** Der Container merkt sich je Aktion „von“ und
„nach“, `afterOwnChanges` aus `version.ts` hebt damit die Version des Entwurfs.

```ts
export type OwnChange = { readonly from: number; readonly to: number };

/** Lifts the version of an edit over the user's own changes. Those are no conflict. */
export const afterOwnChanges = (version: number, changes: readonly OwnChange[]): number =>
    changes.reduce((at, { from, to }) => at === from ? to : at, version);
```

Beispiel: „Abstellen erlaubt“ macht aus Version 7 die 8. Ein Entwurf, der bei 7 begann, geht mit 8 hinaus.
Solange eine der beiden Aktionen laeuft, ist auch die andere gesperrt.
Pruefung: `version.test.ts`, dazu ein Test durch den Container: tippen, „Abstellen erlaubt“, speichern. Danach steht
beides auf dem Server, und niemand meldet einen Konflikt.

**3. Lies in `save.ts` nach `version_conflict` neu und mach aus dem eigenen Text ein `saved`.** Dann brauchen Container
und Formular dafuer keinen Sonderfall.

```ts
export type ConflictAnswer =
    | { readonly kind: 'saved'; readonly address: DeliveryAddress }
    | { readonly kind: 'conflict'; readonly current: DeliveryAddress }
    | { readonly kind: 'conflict-unread' }
    | { readonly kind: 'denied' }
    | { readonly kind: 'signed-out' };
```

```ts
/** Our own text is there already: an earlier answer got lost. The backend trims what it stores. */
const isOwn = (sent: AddressToSave, current: DeliveryAddress): boolean =>
    sent.street.trim() === current.street.trim() && sent.city.trim() === current.city.trim();

/** The refusal lacks the new state, so it is read. "Try again" calls this, it never saves. */
export const readAfterConflict = async (
    id: OrderId,
    sent: AddressToSave,
): Promise<ConflictAnswer> => {
    const answer = await loadAddress(id).catch(() => undefined);
    if (answer?.kind !== 'read') {
        return answer ?? { kind: 'conflict-unread' };
    }
    const current = answer.value;
    return isOwn(sent, current)
        ? { kind: 'saved', address: current }
        : { kind: 'conflict', current };
};
```

```ts
        case 401:
            return { kind: 'signed-out' };
        case 400:
        case 403:
        case 409: {
            const { code, errors } = refusalSchema.parse(await answer.json());
            return code === 'version_conflict'
                ? readAfterConflict(id, body)
                : { kind: 'rejected', errors };
        }
```

`loadAddress` gibt `{ kind: 'read', value }` zurueck, bei 401 `{ kind: 'signed-out' }`, bei 403 `{ kind: 'denied' }`,
bei jedem anderen Fehler wirft es. Auch jede andere Abfrage und Aktion trennt 401 so ab. `refusalSchema` liest neben
`errors` auch `code: absent(z.string())`. Jedes andere 409 ist eine Ablehnung mit Text, 403 beim Speichern auch: Wer
nicht speichern darf, darf vielleicht noch lesen.

| Antwort | Container |
|---|---|
| `saved` | Der Entwurf ist fertig. |
| `conflict` | Er zeigt `current` neben der Eingabe. |
| `conflict-unread` | Die Eingabe behaelt ihre alte Version. „Erneut versuchen“ ruft `readAfterConflict` mit dem Text auf, der jetzt im Feld steht. |
| `denied` | Der alte Stand verschwindet, auch das Formular (`ui-data` 11). |
| `signed-out` | Der Text bleibt, alles vom Server verschwindet (`ui-forms` 21). Nach der Anmeldung derselben Person sendet er noch einmal. |
| `rejected` | Text und Formular bleiben, der Grund steht daneben. Er liest neu, und erst ein verbotenes Lesen nimmt den Stand weg. |

Nimm fuer „Erneut versuchen“ nie den frueher gesendeten Text.
Beispiel: „Hafenstrasse 2“ kam an, die Antwort nicht, das Neulesen scheitert. Der Nutzer tippt weiter zu „Hafenstrasse
23“. Mit dem alten Text gaelte das als gespeichert, und die 3 waere weg. So sieht er einen Konflikt.

Bereinigt das Backend mehr als Leerzeichen am Rand, etwa die Schreibweise, vergleich hier genauso. Was du vergisst, wird
nur zur Rueckfrage, es geht nichts verloren.
Pruefung: Tests durch den Container mit dem Server aus [checks](checks.md). Einer stoert nach dem Konflikt das Lesen mit
`unavailable` und liest danach erneut. Einer verliert die Antwort auf Text mit Leerzeichen und speichert noch einmal:
Auf dem Server steht Version 8, nicht 9, und beim Verlassen fragt niemand. Einer tippt vor „Erneut versuchen“ weiter und
sieht den Konflikt. Gegen das echte Backend verbietet einer nur das Speichern, einer auch das Lesen.

**4. Erzeug die Kennung eines neuen Datensatzes einmal beim Oeffnen des Formulars.** Hier liest der Container die Uhr,
mit Begruendung an der Zeile:

```ts
// eslint-disable-next-line no-restricted-syntax -- a new id carries the time it was made
const id = orderIdSchema.parse(newId(new Date()));
```

`newId` steht in [`new-id.ts`](../templates/src/wire/new-id.ts). Es laeuft auch auf einer Seite ohne HTTPS,
`crypto.randomUUID` gibt es dort nicht. Der Zustand des Formulars haelt `id` fest, nach dem Erfolg entsteht eine neue.
Pruefung: Ein Test durch den Container verliert die erste Antwort und sendet noch einmal. Der Server hat danach eine
Bestellung.
