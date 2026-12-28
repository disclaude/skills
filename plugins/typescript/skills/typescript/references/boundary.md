# Grenze

An der Grenze liest ein Zod-Schema, dahinter vertraut der Code dem Typ. Der Typ kommt mit `z.infer` aus dem Schema.
Schemas der Schnittstelle liegen in `src/wire/`, Browser und Worker nutzen dieselben.

```ts
export const orderSchema = versionedSchema
    .extend({
        id: orderIdSchema,
        number: z.int(),
        customer: z.string(),
        status: openEnum(ORDER_STATUSES),
        shipsAt: time,
        canCancel: z.boolean(),
        reason: absent(z.string()),
    })
    .readonly();
export type Order = z.infer<typeof orderSchema>;

export const ordersSchema = tolerantList('orders', orderSchema);
```

`tolerantList`, `openEnum`, `absent` und `time` stehen in [`read.ts`](../templates/src/wire/read.ts).

`versionedSchema` aus [`version.ts`](../templates/src/wire/version.ts) ist der gemeinsame Typ `Versioned` aus
`database` 10 und 11 in `software-engineering`: `id`, `version`, `createdAt`, `updatedAt`, `createdBy` und `updatedBy`,
flach neben den uebrigen Feldern. `extend` gibt der Kennung ihren eigenen Typ. Hat die Tabelle keinen Kopf, beginn mit
`z.object`.

**1. Waehl das Schema nach der Richtung.**

| Was du liest | Schema | Unbekanntes |
|---|---|---|
| Antwort | `z.object` | Feld faellt weg |
| Liste, die nur angezeigt wird | `tolerantList` | Eintrag faellt weg, eine Zeile im Log ohne Werte |
| Liste, die der Client zurueckschreibt | `z.array` | Fehler |
| Einzelwert mit festen Werten | `openEnum` | `'unknown'` |
| Eingabe im Worker | `z.strictObject` mit Obergrenzen | Fehler, 400 |

Pruefung: Ein Schema bekommt keinen eigenen Test. Eine Antwort laeuft im Test von `model.ts` durch ihr Schema, eine
Eingabe prueft der Integrationstest des Workers. Nur `tolerantList`, `openEnum` und `absent` haben einmal einen,
[`read.test.ts`](../templates/src/wire/read.test.ts).

Den Pfad fuer `field` in der Fehlerantwort baut Zod: `z.core.toDotPath(issue.path)` ergibt `items[1].quantity`. Ist
`issue.path` leer, ist `field` `null`.
`z.strictObject` lehnt auch ein Feld ab, das erst der neue Client schickt. Nimm es eine Version vorher an, siehe
`interface` 13.

**2. Mach aus `null` an der Grenze `undefined` und erst in der Antwort wieder `null`.** `JSON.stringify` laesst
`undefined` weg, das Feld fehlt dann ganz.
Beispiel: `absent(z.string())` liest `null` und ein fehlendes Feld. Hinaus geht `note: order.note ?? null`.
Pruefung: Hinein der Test von `absent`, hinaus der Integrationstest aus Regel 3.

**3. Schick eine Antwort durch ihr Schema, nie das Objekt selbst.** Der Compiler nimmt ein Objekt mit zusaetzlichen
Feldern an, und `Response.json` verschickt sie alle.

```ts
/** Parsing drops what the answer does not name, such as customer. */
export const toAnswer = (order: StoredOrder, status = 200): Response => {
    const canCancel = refusal(order) === undefined;
    const answer = { ...order, note: order.note ?? null, canCancel };
    return Response.json(answerSchema.parse(answer), { status });
};
```

`refusal` ist dieselbe Fachregel wie im Vorgang. Die Oberflaeche bekommt nur ihr Ergebnis (`interface` 10).

Pruefung: Der Integrationstest vergleicht die ganze Antwort, nicht einzelne Felder.

**4. Lies eine Zeile aus D1 mit einem Schema, nicht mit `first<OrderRow>()`.** Das Typargument prueft nichts.

```ts
export const findOrder = async (db: D1Database, id: OrderId): Promise<StoredOrder | undefined> => {
    const row = await db
        .prepare('SELECT id, customer, status, note FROM customer_order WHERE id = ?')
        .bind(id)
        .first();
    return row === null ? undefined : rowSchema.parse(row);
};
```

Pruefung: Review. Ein Typargument an `first` oder `all` ist ein Befund.

Viele Kennungen bindest du als einen JSON-Text. D1 erlaubt hoechstens 100 gebundene Werte je Abfrage, der Text zaehlt
als einer. So liest `product` Namen fuer eine Liste von Bestellungen, `order` ruft nur `lookup.ts` auf:

```ts
// product/repository.ts
const NAMES = 'SELECT id, name FROM product WHERE id IN (SELECT value FROM json_each(?1))';

export const findNames = async (
    db: D1Database,
    ids: readonly ProductId[],
): Promise<ReadonlyMap<ProductId, string>> => {
    const { results } = await db.prepare(NAMES).bind(JSON.stringify(ids)).all();
    return new Map(results.map(row => nameSchema.parse(row)).map(({ id, name }) => [id, name]));
};
```

```ts
// product/lookup.ts
/** For other areas; their access has checked who may see the answer. */
export const productNames = (
    db: D1Database,
    ids: readonly ProductId[],
): Promise<ReadonlyMap<ProductId, string>> => findNames(db, ids);
```

Pruefung: Ein Test im Worker liest 101 Namen auf einmal.

**5. Pack zusammengehoerende Aenderungen in D1 in einen `batch`, den Befehl mit der neuen Version zuletzt.** Jeder
Befehl traegt dieselbe Bedingung, siehe SQLite in `transactions`, `software-engineering`.

```ts
const ADD_MAIL = `
    INSERT INTO outbox (order_id, kind)
    SELECT order_id, 'address-changed' FROM delivery_address
    WHERE order_id = ?1 AND row_version = ?2`;
const SAVE_ADDRESS = `
    UPDATE delivery_address
    SET street = ?3, city = ?4, updated_at = ?5, updated_by = ?6, row_version = row_version + 1
    WHERE order_id = ?1 AND row_version = ?2`;

/** False when somebody changed the address since it was read. */
export const saveAddress = async (db: D1Database, address: AddressToStore): Promise<boolean> => {
    const seen = [address.id, address.version] as const;
    const { street, city, at, by } = address;
    const written = await db.batch([
        db.prepare(ADD_MAIL).bind(...seen),
        // Last, because it raises the version that every statement asks for.
        db.prepare(SAVE_ADDRESS).bind(
            ...seen,
            street,
            city,
            at.toISOString(),
            by,
        ),
    ]);
    return written.at(-1)?.meta.changes === 1;
};
```

Umgekehrt ist die Adresse gespeichert, und die Mail fehlt ohne Fehler.
Pruefung: Ein Test im Worker findet Adresse und Mail, einer mit veralteter Version keines von beiden.

**6. Lies Suchparameter als Text mit Muster, nicht mit `z.coerce`.**

```ts
const pageSchema = z
    .string()
    .regex(/^[1-9]\d*$/)
    .transform(Number)
    .catch(1);
```

Das gilt fuer `URLSearchParams`. TanStack Router macht aus `?page=2` schon selbst die Zahl 2, dort liest dieses Schema
immer Seite 1. Nimm in `validateSearch` `z.int().min(2).optional().catch(undefined)` und beim Lesen `page = 1`. Mit
`.min(1).catch(1)` schreibt der Router `?page=1` in die Adresse.

`z.coerce.number()` macht aus einem leeren Text `0`, `z.coerce.boolean()` aus `'false'` ein `true`.
Pruefung: Review. `z.coerce` an einem Suchparameter ist ein Befund.

**7. Ruf den Server nur ueber `call` aus [`call.ts`](../templates/src/wire/call.ts) auf.** Es bricht nach acht Sekunden
ab, auch mitten im Lesen der Antwort. `fetch` allein wartet, solange die Verbindung steht. Es nimmt `setTimeout` statt
`AbortSignal.timeout`, damit ein Test die Uhr stellen kann.
Es meldet auch die Version aus jeder Antwort an [`app-version.ts`](../templates/src/wire/app-version.ts) weiter.
`isNewer` vergleicht dort nach Zahlen (`ui-data` 16), als Text waere 1.10.0 aelter als 1.9.0. Nennt eine
Seite keine Zahl, etwa `dev` (`operations` 5), gibt es keinen Hinweis.
Pruefung: Linter, `fetch(…)` ausserhalb von `call.ts` ist rot.

**8. Leg einen Datensatz mit Kennung aus dem Browser in einem `batch` ohne `ON CONFLICT` an.** Eine vergebene Kennung
laesst ihn scheitern, danach liest du den vorhandenen Datensatz. Das ist `transactions` 10 aus `software-engineering`
fuer D1.

```ts
/** Stores order and mail, or returns what a faster attempt stored under the same id. */
export const addOrder = async (db: D1Database, order: NewOrder): Promise<StoredOrder> => {
    const { id, customer, note } = order;
    try {
        // No ON CONFLICT: a taken id has to fail, or the mail goes out a second time.
        await db.batch([
            db.prepare(ADD_ORDER).bind(
                id,
                customer,
                note ?? null,
            ),
            db.prepare(ADD_CONFIRMATION).bind(id),
        ]);
    } catch (error) {
        const stored = await findOrder(db, id);
        if (stored === undefined) {
            throw error;
        }
        return stored;
    }
    return {
        id,
        customer,
        note,
        status: 'open',
    };
};
```

```ts
export const placeOrder = async (db: D1Database, order: NewOrder): Promise<PlaceResult> => {
    const stored = await findOrder(db, order.id) ?? await addOrder(db, order);
    return isSameAttempt(order, stored) ? { kind: 'placed', order: stored } : { kind: 'id-taken' };
};
```

```ts
/** Compares what the customer sent. The status may have changed since the first attempt. */
export const isSameAttempt = (sent: NewOrder, stored: StoredOrder): boolean =>
    sent.customer === stored.customer && sent.note === stored.note;
```

- Frag nicht den Text des Fehlers ab. Gibt es den Datensatz danach nicht, war es ein anderer Fehler, und er geht weiter.
- Mit `ON CONFLICT (id) DO NOTHING` laeuft der `batch` weiter: Es bleibt bei einer Bestellung, aber es gibt zwei Mails.
- Vergleich nur, was der Kunde geschickt hat. Der Status darf sich seit dem ersten Versuch geaendert haben.
- `.trim()` steht im Schema der Eingabe, damit gespeichert und verglichen wird, was bereinigt ist. `orderIdSchema` dort
  lehnt jede Kennung ab, die keine UUIDv7 ist.

Pruefung: Fuenf Faelle im Worker: derselbe Versuch zweimal, gleichzeitig, fremder Besitzer, anderer Inhalt, kaputte
Kennung. Ohne das `catch` ist der gleichzeitige rot.

**9. Nimm in einem kleinen Skript im Browser `zod/mini`.** Gepackt sind es 5 KB statt 22 KB. In einer Anwendung mit
React oder Solid bleibt es bei `zod`, eine Insel auf einer sonst statischen Seite zaehlt als kleines Skript.

```ts
import * as z from 'zod/mini';

/** Read by a small script in the page, so it stays apart from the schemas in zod. */
export const failuresSchema = z.object({
    errors: z.array(z.object({ field: z.nullable(z.string()), message: z.string() })),
});
```

Das Schema liegt in einer eigenen Datei. `read.ts` und `version.ts` importieren `zod`, und schon einer davon bringt die
22 KB zurueck. `call.ts` und `new-id.ts` importieren kein Paket. Statt `.nullable()` und `.optional()` am Wert schreibst
du `z.nullable(…)` und `z.optional(…)`.
Pruefung: Review der Importe des Skripts.

**10. Setz im Worker `App-Version` in `fetch`, hinter allen Routen (`interface` 14).** So traegt sie auch 404 und 500.

```ts
const answer = await route(request, env);
answer.headers.set('app-version', env.APP_VERSION);
return answer;
```

Eine Antwort aus einem weitergereichten `fetch` laesst sich nicht aendern, bau sie vorher mit `new Response(…)` neu. Die
HTML-Datei liefert Cloudflare von selbst mit `max-age=0, must-revalidate`, das wirkt wie `no-cache`.
Pruefung: Ein Test im Worker liest den Kopf an einer gueltigen und an einer unbekannten Adresse.
