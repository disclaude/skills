# Pruefung

## Compiler

[`tsconfig.base.json`](../templates/tsconfig.base.json) geht ueber `strict` hinaus:

| Option | Faengt |
|---|---|
| `noUncheckedIndexedAccess` | `orders[0]` ohne Pruefung auf `undefined` |
| `exactOptionalPropertyTypes` | `{ reason: undefined }`, wo das Feld fehlen muss |
| `erasableSyntaxOnly` | `enum` und alles, was `node` nicht direkt ausfuehrt |
| `verbatimModuleSyntax` | Typen ohne `import type` |

Browser und Worker sind zwei Programme, weil beide `Request` und `Response` verschieden beschreiben. Gemeinsames wie
`src/wire/` prueft der Compiler in beiden. Eine Datei, die in keinem Programm liegt, prueft er nie. ESLint meldet sie.

Schreib Importe relativ mit Endung, `./model.ts`. So laeuft dieselbe Datei in `node --test`, im Bundler und im Worker.

## ESLint

[`eslint.config.js`](../templates/eslint.config.js) erzwingt Regeln aus `software-engineering`:

| Regel dort | Hier |
|---|---|
| `ground-rules` 1 und 2 | `prefer-const`, `no-param-reassign` mit `props` |
| `ground-rules` 3 und 4 | `readonly` an jedem Feld und jeder Liste, ausser an lokalen Variablen |
| `ground-rules` 8 | kein `let` auf oberster Ebene, kein `new Date()` und `Date.now()` |
| `ground-rules` 10 | kein `any`, kein `!`, kein ungepruefter Cast mit `as` |
| `ui-components` 1, 5 und 9 | Eine View importiert weder `wire/`, `queries.ts` noch Router. Zeiten formatiert nur `time.ts`. |
| `ui-components` 9 | auch ein Container liest keine Uhr, die Zeit kommt aus der Abfrage. Ohne Query steht eine begruendete Ausnahme an der Zeile. |
| `ui-data` 6 | kein ausgeschriebener `queryKey` ausserhalb von `queries.ts` |
| `ui-data` 14 | kein `fetch` ausserhalb von `wire/call.ts` |
| `ui-look` 3 und 4 | kein Klick ohne Tastaturweg, kein Knopf und kein Feld ohne Namen |
| `ui-look` 13 | Ein Bild (`*.stories.tsx`) importiert weder `wire/`, `queries.ts`, Router noch einen Container. |
| `backend-layers` 1 bis 3, 6 und 8 | `route.ts` ruft nur den Zugang, `rules.ts` und `model.ts` kennen kein Paket, SQL steht nur in `repository.ts`, das eines anderen Fachgebiets ist gesperrt |
| `tests` 4 und 7 | kein `setTimeout` und kein `waitForTimeout` in Tests, kein `mock` aus `node:test`, kein `vi.mock`, `vi.fn` und `vi.spyOn` |
| `naming` 6 | ab drei Parametern oder Argumenten je eines pro Zeile |

- Container heissen `…Area.tsx` oder liegen in `src/routes/`, der Start der Anwendung ist `src/main.tsx`. Jede andere
  `.tsx` gilt als View.
- Der Router kennt seine Adressen ueber ein `interface`, das du ergaenzt. Das ist nur in `src/router.ts` erlaubt.
- Kreise zwischen Fachgebieten und Joins auf fremde Tabellen sieht der Linter nicht, sie bleiben Review.
- Ein spaeterer Block ersetzt die Optionen derselben Regel, er ergaenzt sie nicht. Bau jeden Block mit `imports(…)` und
  `syntax(…)`.
- Muster in `no-restricted-imports` kennen kein `{a,b}`: Die Regel bleibt still gruen. Schreib jedes Muster einzeln.
- `no-restricted-imports` sieht kein `import()`, das prueft ein eigener Eintrag.
- `() => props.onAction(…)` ist erlaubt, `return props.onAction(…)` in geschweiften Klammern nicht.
- `control-has-associated-label` meldet auch ein Feld, das richtig in seinem `<label>` steht. Felder sind dort deshalb
  ausgenommen, `BARE_FIELD` prueft sie: Es verlangt `<label>` darum, `aria-label`, `aria-labelledby` oder `id`. Ob zur
  `id` ein `<label>` gehoert, prueft das Review.
- `LOST_SPACE` meldet einen Zeilenumbruch zwischen Text und Wort-Element oder Wert, denn JSX streicht ihn: Aus
  `Diese Bestellung ist`, Umbruch, `<b>storniert</b>` wird „iststorniert“. Schreib `{' '}` ans Ende der Zeile.
  Zwei Werte untereinander und eigene Bausteine wie `<PlainLink>` meldet es nicht.
- Bau gegen jede neue Regel einmal einen Verstoss ein und sieh sie rot.

## Aussehen

ESLint formatiert auch. `npm run format` stellt alles her, `npm run lint` scheitert, solange etwas fehlt. Nimm keinen
zweiten Formatter dazu, er macht den Umbruch rueckgaengig.

Den Umbruch macht die eigene Regel [`arguments-per-line`](../templates/checks/arguments-per-line.js), denn keine fertige
deckt Aufrufe, Funktionen mit mehrzeiligem Rumpf und Funktionstypen zugleich ab:

```ts
    return toStatus(await cancelAsCustomer(
        db,
        customer,
        orderId.data,
    ));
```

Zwei Argumente bleiben auf einer Zeile. Nur wenn sie dort nicht unter 100 Zeichen passen, steht auch hier je eines pro
Zeile.

- JSX ueber mehrere Zeilen steht auch als einziges Argument auf eigenen Zeilen, etwa in `render(…)`.
- Eine zu lange Zeile meldet der Linter, umbrechen musst du sie selbst. Ein Text, der allein in seiner Zeile steht, darf
  laenger sein.
- Die Klammern `()` sind in `list-style` ausgeschaltet. Zwei Regeln fuer dieselbe Klammer heben sich gegenseitig auf.
- `jsx-one-expression-per-line` bleibt aus: Ihre Korrektur kann ein Leerzeichen zwischen Text und Ausdruck verlieren.
- JSON, CSS und Markdown formatiert niemand.

## CSS

[`styles.test.ts`](../templates/checks/styles.test.ts) liest jede `.css` und jeden `<style>`-Block in `.astro` unter
`src/`. Er laeuft mit `npm test` und braucht kein Paket.

| Rot | Statt dessen |
|---|---|
| feste Farbe ausserhalb der Tokens, auch als Name, in `color-mix` oder als Ersatzwert in `var` | `var(--danger)` |
| Token mit Farbe ohne Dunkel | `light-dark(#a3161b, #ff9c97)`, auch wenn beide gleich sind |
| `color-scheme: light dark` fehlt in den Tokens | `light-dark()` zeigt sonst immer Hell |
| zu schwacher Kontrast eines Paars aus `PAIRS` | andere Farbe |
| `@media` mit Breite | `@container` |

- Die Farben stehen in [`src/styles/tokens.css`](../templates/src/styles/tokens.css), jede andere Datei nutzt `var(…)`.
  Liegt sie woanders, aender `TOKENS`.
- Trag in `PAIRS` jedes Paar ein, das eine View zeigt. Ob eines fehlt, prueft das Review.
- Den Kontrast rechnet er fuer `#rrggbb` und `oklch(0.6 0.1 30)`. Anderes in einem Paar, etwa `color-mix` oder eine
  durchscheinende Farbe, ist ein Fehler, kein Bestanden.
- Farben im `style`-Attribut und in `.scss` sieht er nicht.

## Bilder im Katalog

[`pictures.test.ts`](../templates/checks/catalog/pictures.test.ts) setzt `ui-look` 20 und 22 um. Er oeffnet jedes Bild
des gebauten Katalogs in Chromium, hell und dunkel, bei 320 und 1280 Pixeln, laesst axe darueber laufen und misst den
Ueberlauf. Dazu kommen die Pakete `axe-core` und `@playwright/test` und diese Befehle:

```json
        "test:catalog": "playwright test --config checks/catalog/playwright.config.ts",
        "check:catalog": "npm run catalog && npm run test:catalog",
```

- Er liest `.catalog/`, ob von Storybook oder von Astro, und braucht keinen Server. `test-results/` gehoert in
  `.gitignore`.
- Er laeuft im Image `mcr.microsoft.com/playwright` in genau der Version von `@playwright/test`. `happy-dom` kennt weder
  Kontrast noch Breite.
- Gib `body` in den Stylesheets `background: var(--page)` und `color: var(--text)`. Sonst haelt axe den Kontrast fuer
  unsicher, und der Vergleich von Hell und Dunkel ist rot.
- `target-size` verlangt 24 Pixel. Ein Knopf ohne eigenes CSS ist niedriger, stehen zwei nebeneinander, ist er rot.
- Eine Ausnahme steht in `EXCEPTIONS`, mit Bild, Regel und Grund.
- Was hinter einem offenen Dialog liegt, prueft axe nicht. Es braucht ein Bild ohne Dialog.
- Er sieht nicht, wenn ein Bild wie eine Flagge fehlt. Das prueft das Review.

Pruefung: Einmal zur Probe ein Knopf ohne Namen mit 400 Pixel Breite. Rot sind `button-name` und bei 320 der Ueberlauf.

## Bestand

ESLint fuehrt die Restliste aus `ground-rules` selbst:

1. `eslint . --suppress-all` schreibt `eslint-suppressions.json` mit der Zahl je Datei und Regel. Check sie ein.
2. Ein Verstoss mehr macht den Lauf rot, eine neue Datei beginnt bei null.
3. Ein Verstoss weniger macht ihn auch rot, bis `eslint . --prune-suppressions` die Zahl senkt.

## Tests

`check` ruft jede Art von Test auf. Startet der Container keinen Browser, bekommen die Browsertests `test:browser` und
einen eigenen Pruefbefehl `check:browser`. Dass die CI beide startet, prueft das Review. Wann `check:browser` und
`check:catalog` nicht bei jedem Lauf dabei sind, sagt `tests` 6 in `software-engineering`.
[`package.test.ts`](../templates/checks/package.test.ts) meldet einen Befehl `test…`, den kein `check…` aufruft, und
Testdateien, fuer die es keinen Befehl gibt:

| Dateien | Befehl |
|---|---|
| `src/**/*.test.tsx` | `test:component` |
| `src/worker/**/*.test.ts` | `test:worker` |
| alle anderen `.test.ts` in `src/` | `test` |

`src/!(worker)/**` trifft nur Unterordner. `src/time.test.ts` laeuft deshalb ueber ein eigenes Muster, `src/*.test.ts`.

**1. Pruef reine Funktionen mit `node --test`, Bausteine und Worker mit Vitest.** `node --test` fuehrt `.ts` direkt aus,
aber kein `.tsx`.
Beispiel: Je Zustand eine Antwort durch das Schema und `toOrderRow`, verglichen mit `states.ts`.

**2. Pruef den Worker durch seine Schnittstelle, in der echten Laufzeit mit echtem D1.**

```ts
const cancel = (customer: string, id: string): Promise<Response> =>
    exports.default.fetch(`https://shop.example/orders/${id}/cancel`, {
        method: 'POST',
        headers: { 'x-customer': customer },
    });

beforeAll(() => applyD1Migrations(env.DB, env.MIGRATIONS));
```

`env` und `exports` kommen aus `cloudflare:workers`, `applyD1Migrations` aus `cloudflare:test`. Den Typ von `MIGRATIONS`
ergaenzt [`test-env.d.ts`](../templates/src/worker/test-env.d.ts). Mit `x-customer` meldet sich nur der Test an: Die
ausgelieferte Anwendung liest den Kunden aus der Sitzung und nie aus diesem Kopf.

Auf fremde Daten (`backend-layers` 5) prueft ein Test so: Er legt eine Bestellung von `alex` an und fragt als `kim`:
Lesen und Stornieren ergeben 403, die Liste enthaelt sie nicht.

**3. Leg Bausteintests als `OrderRow.test.tsx` neben den Baustein.** Wann es einen gibt, sagt `tests-ui` 2 in
`software-engineering`, wie der Baustein in den Test kommt, der Skill des Frameworks. Ohne Worker startet sie
`"test:component": "vitest run"`, und `check` ruft den Befehl auf.

Mit Worker haben beide in `vitest.config.ts` einen eigenen Eintrag:

```ts
const sequence = { shuffle: true };
const readMigrations = () => readD1Migrations('./migrations');

export default defineConfig(async () => ({
    test: {
        projects: [
            {
                test: { name: 'worker', include: ['src/worker/**/*.test.ts'], sequence },
                plugins: [
                    cloudflareTest({
                        wrangler: { configPath: './wrangler.jsonc' },
                        miniflare: { bindings: { MIGRATIONS: await readMigrations() } },
                    }),
                ],
            },
            {
                test: {
                    name: 'component',
                    environment: 'happy-dom',
                    include: ['src/**/*.test.tsx'],
                    sequence,
                },
            },
        ],
    },
}));
```

Die Befehle heissen dann `vitest run --project component` und `vitest run --project worker`.

**4. Nimm fuer die acht Faelle aus `tests-ui` 4 den Server aus
[`test-server.ts`](../templates/src/wire/test-server.ts).** Im Test schreibst du nur das Backend dazu. Es haelt seinen
Stand und antwortet je nach Version, mit denselben Texten und Codes wie das echte. Es kennt mindestens zwei Datensaetze.
Ohne Vertragsdatei baut es jede Antwort mit dem Schema, durch das auch der Worker antwortet, etwa
`addressAnswerSchema.parse(…)`. Es liegt dafuer in `src/wire/`. Das Schema, mit dem der Client liest, genuegt nicht:
`openEnum` macht aus dem Tippfehler `shiped` still `'unknown'`, und `tolerantList` laesst die Zeile weg.

```ts
const open = async () => {
    const shop = createShop();
    const server = await startServer(shop.answer);
    onTestFinished(server.stop);
    window.location.href = server.url;
    return { shop, server };
};
```

Den Kern von `shop.answer` bildet der Vergleich der Version. `move` speichert den bereinigten Text mit der naechsten
Version, `refuse` baut die Fehlerantwort:

```ts
        if (version === address.version) {
            return { status: 200, body: move(number, street) };
        }
        const { status, body: refusal } = refuse(409, 'Die Adresse wurde inzwischen geändert.');
        return { status, body: { ...refusal, code: 'version_conflict' } };
```

`shop.answer` bekommt `{ route, body }` und gibt `{ status, body }` zurueck. `route` ist Methode und Pfad, etwa
`'PUT /api/orders/…/address'`. `disturb` stoert eine Route, bis der Test die zurueckgegebene Funktion aufruft:

| Fall in `tests-ui` 4 | Aufruf | Erreicht das Backend |
|---|---|---|
| spaete Antwort | `disturb(route, 'late')`, die Funktion gibt die Antwort frei | ja, die Antwort traegt den Stand der Anfrage |
| 503 | `disturb(route, 'unavailable')` | nein |
| verlorene Antwort | `disturb(route, 'lost')` | ja |
| kein Netz | `disturb(route, 'offline')` | nein |
| anderer Datensatz, Verlassen | ohne Stoerung | ja |
| Sitzung abgelaufen | ohne Stoerung. `shop` merkt sich, wer angemeldet ist, und antwortet ohne Sitzung ueberall mit 401. | ja |
| neue Version | ohne Stoerung. `shop` gibt neben `status` und `body` erst `version: '1.10.0'` zurueck, dann `'1.9.0'`. | ja |

- Warte bei `late` erst mit `await expect.poll(() => server.waiting(route)).toBe(1)`, bis die Anfrage da ist.
- Soll ein altes Lesen nach dem neuen ankommen, ruf danach `server.calm(route)` auf: Neue Anfragen gehen durch, die alte
  Antwort wartet weiter, bis du sie freigibst.
- Vergleich danach die Seite und `shop.addresses`, nie, was gesendet wurde.
- `happy-dom` schreibt abgebrochene Verbindungen ins Log. Das ist kein Fehler des Tests.
