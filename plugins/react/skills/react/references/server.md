# Server

Nur mit TanStack Start. Ein neues Projekt braucht dafuer einen Grund in einer Decision, etwa eine oeffentliche Seite.

So setzt Start `security` 7 hinter Cloudflare Access um.

**1. Nenn jede Server Function `private…Fn` oder `public…Fn` und bring das in ihre Adresse.** Start liefert alle unter
`/_serverFn/<id>` aus.
Beispiel: Die Seite `/private/orders` liegt hinter Access. `listOrdersFn` liefert dieselben Bestellungen trotzdem jedem,
weil ihre Adresse nicht unter `/private/` steht.

```ts
/** Access protects paths, so the path of a server function has to say whether it is private. */
const toFunctionId = ({ filename, functionName }: Named): string => {
    const visibility = /^(private|public)[A-Z]/.exec(functionName)?.[1];
    if (visibility === undefined) {
        throw new Error(`${functionName} in ${filename} must start with private or public.`);
    }
    const hash = createHash('sha256').update(`${filename}--${functionName}`).digest('hex');
    return `${visibility}_${hash}`;
};
```

In `vite.config.ts` steht `tanstackStart({ serverFns: { generateFunctionId: toFunctionId } })`.

| Name | Zugriff |
|---|---|
| `privateListOrdersFn` | nur hinter Access |
| `publicOrderFn` | jeder, die Funktion prueft selbst, etwa ein Geheimnis im Argument |

Pruefung: Der Bau scheitert an jedem anderen Namen. Im Entwicklungsmodus vergibt Start eigene Kennungen.

**2. Lehn in `src/server.ts` ohne den Kopf von Access alles unter `/_serverFn/` ab, was nicht `public_` ist.** Dekodier
den Pfad vorher, Start tut es auch.

```ts
/** Closed even if nobody set up Access for the path. It does not check the token. */
export default createServerEntry({
    fetch: request => {
        // Start decodes the path as well, so %70rivate_ reaches the same function.
        const pathname = decodeURIComponent(new URL(request.url).pathname);
        const isPrivate = pathname.startsWith('/_serverFn/') && !pathname.startsWith('/_serverFn/public_');
        return isPrivate && !request.headers.has(PROOF)
            ? new Response('Forbidden', { status: 403 })
            : handler.fetch(request);
    },
});
```

`PROOF` ist `cf-access-jwt-assertion`. Das Token ist damit noch nicht geprueft, `security` 7 also erst zum Teil
erfuellt: Wer den Worker an Access vorbei erreicht, kommt mit einem erfundenen Kopf durch.

- Setz in `wrangler.jsonc` ausdruecklich `"workers_dev": false` und `"preview_urls": false`. Sonst hat der Worker
  Adressen unter `workers.dev`, vor denen Access nicht von selbst steht.
- Laesst Access nur nach der IP-Adresse durch, schickt es kein Token mit. Dann entfaellt diese Pruefung, und allein
  Access schuetzt.

Pruefung: Den gebauten Server ohne den Kopf aufrufen. `/_serverFn/private_<id>`, `/_serverFn/%70rivate_<id>` und
`/%5FserverFn/private_<id>` ergeben 403, kaputte Kodierung wie `%zz` ergibt 400. Die zwei Angaben in `wrangler.jsonc`
prueft das Review.

**3. Leg in Access zuerst das Ziel `/_serverFn/private*` an, dann liefer aus.** Es gehoert in dieselbe Anwendung wie
`/private/*`. Umgekehrt sperrst du dich aus.
Pruefung: Review der Reihenfolge im Pull Request.

**4. Nimm `createCsrfMiddleware` selbst auf, sobald es `src/start.ts` gibt.** So setzt Start `security` 12 um. Ohne die
Datei schuetzt es Server Functions von selbst, mit ihr nur, was in `requestMiddleware` steht. Server Routes sind nie von
selbst geschuetzt.

```ts
// src/start.ts
const csrf = createCsrfMiddleware({ filter: ({ handlerType }) => handlerType === 'serverFn' });

export const startInstance = createStart(() => ({ requestMiddleware: [csrf] }));
```

Beispiel: `src/start.ts` bekommt nur eine Zeile fuers Log. Ab da nimmt jede Server Function Anfragen von fremden Seiten
an.
Pruefung: Aufruf des gebauten Servers mit `Sec-Fetch-Site: cross-site` und dem Kopf von Access ergibt 403.
