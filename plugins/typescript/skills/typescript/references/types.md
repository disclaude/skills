# Typen

**1. Schreib Zustaende, Ergebnisse und Aktionen als Union und behandle sie mit `switch` ohne `default`.**

```ts
const toState = (order: Order, now: Date): OrderState => {
    switch (order.status) {
        case 'open':
            return {
                kind: 'open',
                shipsIn: until(order.shipsAt, now),
                canCancel: order.canCancel,
            };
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

Ein Teil mit `state: OpenState` nimmt keine stornierte Bestellung an. `OpenState` traegt auch `canCancel`. Pruefung: Der
Compiler.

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

Geld ist `z.object({ amount: z.int(), currency: z.enum([…]) })`. Die Anzeige nimmt die Nachkommastellen aus einer
eigenen Liste, nicht aus `Intl`. Das nennt fuer HUF 0 statt 2 und zeigte aus 19,99 HUF das Hundertfache:

```ts
// money.ts
// From ISO 4217. Intl differs for some currencies, for HUF it says 0.
const DECIMALS: Readonly<Record<Money['currency'], number>> = { EUR: 2, HUF: 2, JPY: 0, KWD: 3 };

export const money = ({ amount, currency }: Money): string => {
    const digits = DECIMALS[currency];
    return new Intl.NumberFormat('de-DE', {
        style: 'currency',
        currency,
        minimumFractionDigits: digits,
        maximumFractionDigits: digits,
    }).format(amount / 10 ** digits);
};
```

Pruefung: Der Compiler meldet eine Waehrung, die in `DECIMALS` fehlt.

**5. Gib erwartete Ausgaenge als Union zurueck und wirf nur Unerwartetes.** Am Typ steht nicht, was eine Funktion wirft.

```ts
export const cancelOrder = async (
    db: D1Database,
    order: StoredOrder,
    actor: Actor,
): Promise<CancelResult> => {
    const refused = refusal(order);
    if (refused !== undefined) {
        return refused;
    }
    const saved = await saveCancelled(
        db,
        order,
        actor,
    );
    if (saved) {
        return { kind: 'cancelled' };
    }
    // Another request was faster, so the new state decides.
    const current = await findOrder(db, order.id);
    if (current === undefined) {
        return { kind: 'not-found' };
    }
    return cancelOrder(
        db,
        current,
        actor,
    );
};
```

`refusal` ist die Fachregel: `already-shipped`, `already-cancelled` oder `undefined`, wenn nichts dagegen spricht.

Der Eingang macht mit einem `switch` ueber `result.kind` Status und Text daraus. Ein neuer Ausgang ohne Status
uebersetzt nicht.
