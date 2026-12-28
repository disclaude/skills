# Pruefung

Zu den Befehlen aus dem Skill `typescript` kommen diese:

```json
        "build": "astro build",
        "catalog": "astro build --root catalog",
        "test:site": "node --test \"checks/site/*.test.ts\"",
        "test:browser": "playwright test",
        "check:browser": "npm run build && npm run test:browser",
```

Dazu die Pakete `astro`, `@astrojs/solid-js`, `@astrojs/sitemap`, `solid-js` und `@solidjs/web`, zum Entwickeln
`@astrojs/check`, `@playwright/test`, `eslint-plugin-astro` und `eslint-plugin-solid`.

`typecheck` ruft `astro sync` und `astro check` statt `tsc -p tsconfig.json`. `check` ruft nach den Tests erst `build`
und `catalog`, dann `test:site`.

Ohne Worker entfallen `wrangler types`, `tsc` und `test:worker`. `.astro/`, `.catalog/`, `dist/` und `test-results/`
gehoeren in `.gitignore`.

## Welche Tests eine Inhaltsseite braucht

| Test | Prueft |
|---|---|
| Schema beim Bau | jede Inhaltsdatei |
| `model.test.ts` mit `node --test` | Preis, Datum und Adresse je Sprache, gegen `states.ts` |
| [`site.test.ts`](../templates/checks/site/site.test.ts) nach dem Bau | die Ebene „Gebaute Seite“ aus `tests` 8, dazu Anker, `canonical`, Policy, Sitemap |
| Worker mit Vitest | jeder Ausgang der Route, siehe `typescript` |
| Browser | je Insel der Hauptweg, siehe unten |

Eine einzelne `.astro`-Datei bekommt keinen Test. Ihr Aussehen zeigt der Katalog, ihren Inhalt prueft `model.test.ts`.
Die Container API von Astro, die das koennte, heisst noch `experimental`.

## Browsertest je Insel

[`playwright.config.ts`](../templates/playwright.config.ts) startet die gebaute Seite samt Worker und lokalem D1.
[`order.test.ts`](../templates/checks/browser/order.test.ts) ist das Muster:

| Weg | Prueft |
|---|---|
| zweimal bestellen | zwei Bestellungen, danach steht der Fokus auf der Ueberschrift |
| tippen, waehrend das Skript zurueckgehalten wird | der Text bleibt und kommt an |
| nach „Zurueck“ absenden | auch der wieder eingesetzte Text kommt an |
| Antwort verlieren, noch einmal senden | eine Bestellung |

- Er braucht Chromium. Nimm das Image `mcr.microsoft.com/playwright` in genau der Version von `@playwright/test`, etwa
  `v1.65.1-noble`. Hat der Devcontainer keinen Browser, laeuft in diesem Image nur
  `check:browser`.
- Jeder Test bestellt mit eigener E-Mail und zaehlt danach in D1, nicht die Aufrufe.
- Die verlorene Antwort steht hier statt in einem Test durch den Container (`tests-ui` 4), denn der echte Worker laeuft
  schon. Laedt die Insel auch, gelten fuer die uebrigen Faelle die Tests aus `solid`.

## ESLint

Ergaenz `eslint.config.js` aus dem Skill `typescript`. ESLint formatiert Kopf, Vorlage und Skript der `.astro`-Datei,
den Inhalt von `<style>` nicht.

```js
import astro from 'eslint-plugin-astro';
```

```js
import solid from 'eslint-plugin-solid/configs/v2-strict';
```

`LOST_SPACE` steht schon in der Vorlage, die Bloecke unten wenden es auf `.astro` an.

In `VIEW` kommt `'astro:content'` zu `'**/queries.ts'`. Unter `ignores` stehen dazu `'**/.astro/'` und `'.catalog/'`.
Die beiden Bloecke mit `BASE` und mit `strictTypeChecked` gelten auch fuer `.astro`:

```js
        files: ['**/*.{ts,tsx,astro}'],
```

Vor `DYNAMIC`:

```js
const RAW_HTML = [
    'Only JsonLd.astro writes unescaped.',
    'JSXNamespacedName[namespace.name="set"][name.name="html"]',
];
const INLINE = [
    'Astro neither bundles nor checks such a script.',
    'JSXNamespacedName[namespace.name=/^(is|define)$/][name.name=/^(inline|vars)$/]',
];
const HYDRATED = [
    'Only a page starts an island.',
    'JSXNamespacedName[namespace.name="client"]',
];
```

Hinter `ACCESSIBLE`:

```js
const ACCESSIBLE_ASTRO = {
    'astro/jsx-a11y/control-has-associated-label':
        ACCESSIBLE['jsx-a11y-x/control-has-associated-label'],
};
```

Hinter dem Block mit `rules: ACCESSIBLE`:

```js
    {
        files: ['**/*.astro'],
        extends: [astro.configs['jsx-a11y-strict']],
        rules: {
            ...ACCESSIBLE_ASTRO,
            ...syntax(
                ...CLOCK,
                FETCH,
                ...LOST_SPACE,
                RAW_HTML,
                INLINE,
                BARE_FIELD,
            ),
        },
    },
    {
        files: ['src/**/*.astro'],
        ignores: ['src/pages/**', 'src/layouts/**'],
        rules: {
            ...imports(...VIEW, NO_WORKER),
            ...syntax(
                ...CLOCK,
                FETCH,
                ...LOST_SPACE,
                RAW_HTML,
                INLINE,
                HYDRATED,
                BARE_FIELD,
            ),
        },
    },
    {
        files: ['src/shared/json-ld/JsonLd.astro'],
        rules: syntax(...CLOCK, INLINE),
    },
    { files: ['**/*.tsx'], extends: [solid] },
    ...astro.configs.recommended,
    // The parser hands each <script> on as a file of its own, without types.
    { files: ['**/*.astro/*.ts'], extends: [tseslint.configs.disableTypeChecked] },
```

## Katalog

`catalog/` ist eine eigene Astro-Seite. `astro build --root catalog` baut sie nach `.catalog/`, in den Laden gelangt
nichts davon. [`pictures.ts`](../templates/catalog/pictures.ts) sucht jede View unter `src/<Fachgebiet>/<Baustein>/`, ob
`.astro` oder `.tsx`, und zeichnet je Eintrag in `states.ts` ein Bild. Niemand traegt etwas ein.

- Fehlt `states.ts` neben einer View, scheitert der Bau. Ein Baustein ohne Zustaende hat einen einzigen, `filled: {}`.
- Hat der Inhalt eine Union, nennt der Typ in `states.ts` deren Faelle. Ein neuer Fall ohne Bild uebersetzt dann nicht:
  `satisfies Record<OrderFormState['kind'] | 'failed', OrderFormContent>`.
- Ein Grundbaustein (`ui-building` 9) hat in `states.ts` seine Props, `children` wird der Inhalt im Tag. Eine Insel
  bekommt ihn nur so: Astro reicht eine Prop `children` nicht weiter.
- Den Kommentar ueber einem Baustein in `shared/` (`ui-building` 10) zeigt die Liste der Bilder. In `.astro` ist er die
  erste Zeile nach `---`, in `.tsx` steht er direkt ueber `export function`. Fehlt er, scheitert der Bau. Nur `JsonLd`
  hat kein Bild, dort prueft ihn das Review.
- Jeder Baustein bekommt `content` und `locale`, keiner ein `onAction`. Inseln stehen als reines HTML da und melden
  nichts.
- Jedes Bild hat eine Adresse, etwa `/order/order-form/rejected/?theme=dark`.
- Es gibt keine Sammlungen. Eine View, die selbst laedt, faellt hier auf.

`ui-look` 20 und 22 prueft `npm run check:catalog`, siehe „Bilder im Katalog“ unter `checks` im Skill `typescript`. Neu
ist hier nur das Paket `axe-core`. Flaggen braucht der Katalog auch in `catalog/public/flags/`, denn `public/`
liest er nicht.

Besteht ein Projekt vor allem aus Inseln, nimm fuer sie das Storybook aus `solid`.
