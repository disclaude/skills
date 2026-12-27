# Inseln und Server

## Inseln

**1. Start eine Insel nur in `src/pages/` und gib ihr reine Werte.** Die Wurzel ist ein Container, etwa `OrderArea.tsx`,
die View darin baust du nach dem Skill `solid`.

```astro
        <Fragment slot="order">
            <OrderArea client:visible product={product.id} words={copyOf(locale).order} />
            <noscript><p>{copyOf(locale).noScript}</p></noscript>
        </Fragment>
```

| Prop | Kommt im Browser an als |
|---|---|
| Text, Zahl, Liste, Objekt, `Date`, `Map`, `Set`, `URL` | dasselbe |
| Funktion, `Symbol` | `null`, ohne Meldung. Beim Bau war die Funktion noch da. |
| Klasse | Objekt mit den Feldern, ohne Methoden |

Alles, was du uebergibst, steht lesbar im HTML.
Pruefung: Linter, `client:` in einer View ist rot. Funktionen als Prop findet das Review.

**2. Waehl den Start nach dem Ort auf der Seite.**

| Direktive | Wann |
|---|---|
| `client:visible` | Normalfall, laedt erst beim Hinscrollen |
| `client:idle` | sofort sichtbar |
| `client:load` | sofort sichtbar und sofort gebraucht |
| `client:only="solid-js"` | laesst sich beim Bau nicht zeichnen, etwa eine Karte. Mit `slot="fallback"`, sonst bleibt die Stelle leer. |

Ohne Direktive bleibt die Komponente reines HTML und reagiert auf nichts, ohne Meldung.
Pruefung: Review. `client:only` ohne `fallback` ist ein Befund.

**3. Halt in einer Insel nur, was sich bewegt.** Zwei Inseln teilen keinen Kontext. Brauchen sie denselben Zustand, sind
sie eine Insel.

| Insel | Uebertragen, gzip |
|---|---|
| Zaehler mit Solid | 27 KB |
| Solid mit `@tanstack/solid-query` | 41 KB |
| Bestellformular, mit `zod/mini` | 34 KB |
| Zaehler mit React | 60 KB |

Eine Insel, die nur sendet, braucht kein Query: Ein Signal und `call` reichen. Fuer ihre Schemas gilt sie als kleines
Skript, also `zod/mini` nach `boundary` 9 aus `typescript`.
Pruefung: Review der Importe einer Insel.

**4. Lies ein Formular, das nur sendet, beim Absenden aus den Feldern statt aus Signalen.** Text von vor dem Start des
Skripts (`ui-forms` 7) meldet Solid nachtraeglich. Text, den der Browser nach „Zurueck“ wieder einsetzt, meldet niemand:
Er steht im Feld, das Signal ist leer.

```tsx
    // Read from the fields, not from a signal: after "Back" the browser fills them silently.
    const submit = (event: SubmitEvent & { readonly currentTarget: HTMLFormElement }): void => {
        event.preventDefault();
        if (isSending()) {
            return;
        }
        const data = new FormData(event.currentTarget);
```

- `<form method="post">`. Ohne `method` haengt der Browser Name und E-Mail an die Adresse, wenn jemand vor dem Start
  absendet.
- `defaultValue`, nie `value`. Mit `value` war das Feld „Name“ nach einer Ablehnung leer: Solid setzt den Wert neu,
  sobald sich daneben ein Attribut aendert.
- `<noscript>` steht in der `.astro`-Datei neben der Insel. In der Insel neben `<Show>` verschwand damit das ganze
  Formular, sobald das Skript startete, ohne Meldung.

Beim Verlassen warnt so ein Formular nicht, es faellt unter die Ausnahme in `ui-forms` 18.
Bearbeitet das Formular einen vorhandenen Datensatz, gilt stattdessen der Entwurf mit Version aus `solid`.
Pruefung: Je Insel ein Browsertest, siehe [checks](checks.md).

**5. Erzeug die Kennung aus `ui-forms` 10 in der Insel, nie im Kopf der `.astro`-Datei.** Dort entsteht sie beim Bau,
und alle Besucher haben dieselbe.

```tsx
    // One id for all tries: an order that arrived in spite of a time-out is not stored twice.
    // eslint-disable-next-line no-restricted-syntax -- a new id carries the time it was made
    const id = newId(new Date());
```

- `orderIdSchema.parse` entfaellt hier, das Schema braechte `zod` mit. Die Form prueft der Worker.
- Nach dem Erfolg ist dieses Formular weg. Die naechste Bestellung beginnt mit neu geladener Seite und neuer Kennung.
  Bleibt ein Formular stehen, setzt der Container nach dem Erfolg eine neue.

Pruefung: Browsertest. Eine verlorene Antwort ergibt eine Bestellung, zweimal bestellen ergibt zwei.

## Server

**6. Leg Serverlogik in den Worker neben die Seite, nicht nach `src/pages/`.** Dort gelten Schichten, Schemas und Tests
aus `typescript` unveraendert, und die Seite braucht keinen Adapter. In `wrangler.jsonc` kommt nur dazu:

```json
    "assets": {
        "directory": "./dist",
        "run_worker_first": ["/api/*"],
        "html_handling": "force-trailing-slash",
        "not_found_handling": "404-page"
    },
```

Ein Adapter kommt erst mit einer Decision, wenn eine oeffentliche Seite je Anfrage anders aussehen muss, etwa die Suche.
Ein oeffentliches Formular laesst sich massenhaft aufrufen und braucht eine Grenze nach `security` 6. Die Vorlage hat
keine.
Pruefung: Review. `prerender = false` ohne Decision ist ein Befund.

**7. Lass Astro die Content Security Policy schreiben.** `security.csp` in
[`astro.config.ts`](../templates/astro.config.ts) setzt je Seite die Hashes ihrer Skripte und Stile in ein `<meta>`.
`frame-ancestors` gilt dort nicht und steht in [`_headers`](../templates/public/_headers).

- `astro dev` setzt sie nicht. Pruef an der gebauten Seite.
- Eine `.html`-Datei in `public/` bekommt keine. Bau sie als Seite.
- Jedes `style`-Attribut ist gesperrt, auch die Farben von Shiki. Code faerbst du mit `syntaxHighlight: 'prism'`.
- Eine fremde Adresse kommt einzeln in `directives`.

Pruefung: [`site.test.ts`](../templates/checks/site/site.test.ts) verlangt die Policy auf jeder Seite und rechnet die
Hashes nach.

**8. Erklaer eine oeffentliche Einstellung in `env.schema`, nicht mit `import.meta.env`.** Fehlt sie, bricht der Bau.
Mit `import.meta.env.PUBLIC_SITE_KEY` bleibt die Stelle leer, und niemand merkt es. Geheimnisse kennt nur der Worker.
Pruefung: Review auf `import.meta.env`.

**9. Vergleich bei einer Bestellung ohne Anmeldung den ganzen Inhalt.** Sonst gilt `boundary` 8 aus `typescript`. Ein
Gast hat kein Konto. „Gleicher Besitzer“ aus `transactions` 10 heisst hier: dieselbe Kennung und derselbe Inhalt, samt
Name und E-Mail.

```ts
/** A guest has no account. Who sends the same id with the same content is the same guest. */
export const isSameAttempt = (sent: NewOrder, stored: StoredOrder): boolean =>
    sent.product === stored.product
    && sent.quantity === stored.quantity
    && sent.name === stored.name
    && sent.email === stored.email;
```

- Name und E-Mail beweisen nichts, jeder kann sie eintippen. Die Antwort nennt deshalb nur die Kennung, die der Gast
  selbst geschickt hat, keinen Status und nichts aus der Datenbank.
- Die Ablehnung nach `security` 9 schickt ihn zu seinen E-Mails, denn eine Liste seiner Bestellungen hat er nicht:

```ts
const ID_TAKEN = 'Die Bestellung ließ sich nicht anlegen. '
    + 'Sieh in deinen E-Mails nach, ob wir sie schon bestätigt haben.';
```

Beispiel: Die Antwort geht verloren, der Gast aendert die Menge von 2 auf 3 und sendet noch einmal. Er bekommt 409 mit
diesem Text, und es bleibt bei zwei Stueck.
Pruefung: Die fuenf Faelle aus `boundary` 8 im Worker. Fremder Besitzer ist dort ein anderer Name oder eine andere
E-Mail.
