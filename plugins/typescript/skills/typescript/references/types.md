# Typen

**1. Schreib Zustaende, Ergebnisse und Aktionen als Union und behandle sie mit `switch` ohne `default`.**

```ts
const toState = (order: Order, now: Date): OrderState => {
    switch (order.status) {
        case 'open':
            return { kind: 'open', shipsIn: until(order.shipsAt, now) };
        case 'cancelled':
            return { kind: 'cancelled', at: ago(order.updatedAt, now), reason: order.reason };
        case 'unknown':
            return { kind: 'unknown' };
    }
};
```

Pruefung: `switch-exhaustiveness-check`, auch wo der `switch` nichts zurueckgibt. Mit angegebenem Rueckgabetyp meldet es
zusaetzlich der Compiler (TS2366). Ein `default` schuetzt nicht: Der Linter will trotzdem jeden Fall sehen.

Hat ein Repo diese Regel des Linters nicht, prueft `never`:

```ts
const unreachable = (_value: never): never => {
    throw new Error('A case of a union is not handled.');
};
```

`default: return unreachable(action)` uebersetzt nicht mehr, sobald ein Fall fehlt (TS2345). Schreib den Wert nicht in
den Text des Fehlers, er landet sonst im Log.

**2. Schreib erlaubte Werte einmal als Liste und leite Typ, Schema, Filter und Beschriftung daraus ab.**

```ts
/** Every status the shop knows. Schema, filter and address read this list, so it exists once. */
export const ORDER_STATUSES = ['open', 'cancelled'] as const;
export type OrderStatus = typeof ORDER_STATUSES[number];

export const STATUS_WORDS = {
    open: 'Offen',
    cancelled: 'Storniert',
    unknown: 'Unbekannt',
} as const satisfies Record<OrderStatus | 'unknown', string>;

export const STATUS_CHOICES = ORDER_STATUSES.map(value => ({ value, label: STATUS_WORDS[value] }));
```

Das Schema liest `openEnum(ORDER_STATUSES)`, die Adresse
`z.enum(ORDER_STATUSES).optional().catch(undefined)`, das Auswahlfeld zeigt `STATUS_CHOICES`. Kommt `held` in die Liste,
folgen alle drei von selbst. Rot werden die Beschriftung und der `switch` in `toState`.

`satisfies Record` verlangt je Fall einen Wert. Genauso haengen Beispieldaten in `states.ts` und Katalogbilder am Typ.
`const words: Record<string, string>` verliert dagegen die Schluessel, `as` prueft nicht.
Pruefung: Der Compiler, ein fehlender Schluessel ist TS1360. Eine zweite Liste derselben Werte ist ein Befund.

**3. Nimm fuer einen einzelnen Fall `Extract`, statt ihn abzuschreiben.**

```ts
export type OpenState = Extract<OrderState, { readonly kind: 'open' }>;
```

Ein Teil mit `state: OpenState` nimmt keine stornierte Bestellung an. Pruefung: Der Compiler.

**4. Gib jeder Kennung einen eigenen Typ aus ihrem Schema.**

```ts
export const orderIdSchema = z.uuidv7().brand<'OrderId'>();
export type OrderId = z.infer<typeof orderIdSchema>;
```

Eine `CustomerId` oder ein blosser `string` passt nicht mehr an ihre Stelle. Eine `OrderId` entsteht nur mit
`orderIdSchema.parse`, auch in Beispieldaten, nie mit `as`. Der Typ liegt in `order/id.ts`, damit auch die View ihn
nennen darf. Eine neue ist `orderIdSchema.parse(newId(now))`. Hat der Bestand andere UUIDs, bleibt hier `z.uuid()`, und
nur das Anlegen prueft `z.uuidv7()`.
Pruefung: Der Compiler, gegen `as` der Linter mit `no-unsafe-type-assertion`.

**5. Gib erwartete Ausgaenge als Union zurueck und wirf nur Unerwartetes.** Am Typ steht nicht, was eine Funktion wirft.

```ts
export const cancelOrder = async (db: D1Database, order: StoredOrder): Promise<CancelResult> => {
    if (!isCancellable(order)) {
        return { kind: 'already-shipped' };
    }
    const saved = await saveCancelled(db, order);
    return { kind: saved ? 'cancelled' : 'already-shipped' };
};
```

Der Eingang macht mit einem `switch` ueber `result.kind` Status und Text daraus. Ein neuer Ausgang ohne Status
uebersetzt nicht.
