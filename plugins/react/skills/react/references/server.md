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

**2. Lehn in `src/server.ts` ohne gueltiges Token von Access alles unter `/_serverFn/` ab, was nicht `public_` ist.**
Dekodier den Pfad vorher, Start tut es auch. Das Token prueft `jose`:

```ts
// src/access.ts
import { env } from 'cloudflare:workers';
import { createRemoteJWKSet, jwtVerify } from 'jose';

const { ACCESS_ISSUER: issuer, ACCESS_AUDIENCE: audience } = env;
const keys = issuer ? createRemoteJWKSet(new URL('/cdn-cgi/access/certs', issuer)) : undefined;

/** Closed without settings too: jose skips a check it has no expected value for. */
export const isFromAccess = async (token: string | null): Promise<boolean> => {
    if (!token || !issuer || !audience || !keys) {
        return false;
    }
    try {
        await jwtVerify(token, keys, {
            issuer,
            audience,
            algorithms: ['RS256'],
            requiredClaims: ['exp'],
        });
        return true;
    } catch (error) {
        // Only the name: the error carries the claims, so the mail address of the person.
        console.warn('Access proof rejected', error instanceof Error ? error.name : 'unknown');
        return false;
    }
};

// src/server.ts
/** Closed even if nobody set up Access for the path. */
export default createServerEntry({
    fetch: async request => {
        // Start decodes the path as well, so %70rivate_ reaches the same function.
        const pathname = decodeURIComponent(new URL(request.url).pathname);
        const isPrivate = pathname.startsWith('/_serverFn/') && !pathname.startsWith('/_serverFn/public_');
        return isPrivate && !await isFromAccess(request.headers.get('cf-access-jwt-assertion'))
            ? new Response('Forbidden', { status: 403 })
            : handler.fetch(request);
    },
});
```

- `ACCESS_ISSUER` ist die Adresse des Teams ohne Schraegstrich am Ende, etwa `https://acme.cloudflareaccess.com`.
  `ACCESS_AUDIENCE` ist das „Application Audience Tag“ der Anwendung in Access. Beide stehen in der Konfiguration.
- `jose` haelt die Schluessel zehn Minuten und holt sie bei einem unbekannten neu, hoechstens alle 30 Sekunden. Sind
  sie nicht erreichbar, bleibt alles Private zu.
- Nimm nicht `ctx.access`: Start reicht es nicht weiter, und mit statischen Dateien fehlt es ganz.
- Setz in `wrangler.jsonc` ausdruecklich `"workers_dev": false` und `"preview_urls": false`. Sonst hat der Worker
  Adressen unter `workers.dev`, vor denen Access nicht von selbst steht.
- Laesst irgendeine Regel in Access ohne Anmeldung nach IP-Adresse durch, etwa das eigene Netz, fehlt dort das Token,
  und die Pruefung sperrt erlaubte Aufrufe aus. Dann entfaellt nur das Token, abweichend von `security` 7. Der
  Vergleich des Pfads bleibt: Ein privater muss auch so geschrieben sein, wie Access ihn sperrt. Verlass dich nicht
  darauf, dass Access dekodiert.

```ts
        const written = new URL(request.url).pathname;
        const pathname = decodeURIComponent(written);
        const isPrivate = pathname.startsWith('/_serverFn/') && !pathname.startsWith('/_serverFn/public_');
        return isPrivate && !written.startsWith('/_serverFn/private_')
```

Pruefung: Ein Test ruft den gebauten Server auf. `ACCESS_ISSUER` zeigt dabei auf einen eigenen kleinen Server, der unter
`/cdn-cgi/access/certs` einen im Test erzeugten Schluessel ausgibt.

| Aufruf | Antwort |
|---|---|
| gueltiges Token | 200 |
| ohne Token, auch unter `/_serverFn/%70rivate_<id>` und `/%5FserverFn/private_<id>` | 403 |
| erfunden, fremder Schluessel, falscher Aussteller, falscher Empfaenger, abgelaufen, `alg: none` | 403 |
| gueltiges Token, aber `ACCESS_ISSUER` oder `ACCESS_AUDIENCE` fehlt | 403 |
| gueltiges Token, aber die Schluessel sind nicht erreichbar | 403 |
| `public_<id>` ohne Token | 200 |

Entfaellt das Token, ergibt `/_serverFn/private_<id>` 200, die beiden kodierten Pfade weiter 403.
`workers_dev` und `preview_urls` prueft das Review.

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
Pruefung: Aufruf des gebauten Servers mit gueltigem Token aus dem Test zu Regel 2. `Sec-Fetch-Site: cross-site` ergibt
403, `same-origin` ergibt 200. Ohne gueltiges Token kaeme das 403 schon von Regel 2.
