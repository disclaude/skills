# Pruefung

## ESLint

Ergaenz `eslint.config.js` aus dem Skill `typescript`. Alle Regeln laufen mit `--max-warnings 0`, eine Warnung ist also
rot.

```js
import solid from 'eslint-plugin-solid/configs/v2-strict';
```

```js
const COPY = [
    'Copy the answer: select: fresh.',
    'CallExpression[callee.name="queryOptions"]:not(:has(Property[key.name="select"]))',
];
```

Vor den Block fuer die Views:

```js
    { files: ['**/*.tsx'], extends: [solid] },
```

Anstelle des Blocks fuer `queries.ts`:

```js
    {
        files: ['src/**/queries.ts'],
        rules: syntax(
            ...CLOCK,
            SQL,
            FETCH,
            COPY,
        ),
    },
```

Der gebaute Katalog, etwa `.catalog/`, gehoert in die erste Zeile unter `ignores` und in `.gitignore`.

Schalt `solid/reactivity` nicht fuer eine ganze Datei ab. Die Laufzeit meldet dieselbe Stelle als
`STRICT_READ_UNTRACKED`, `untrack` bringt die Meldung nur zum Schweigen.

## Bausteintests

Werkzeug ist Vitest mit `happy-dom`, siehe [`vitest.config.ts`](../templates/vitest.config.ts). Dazu kommt
`@solidjs/testing-library`: `render(() => <AddressForm … />)`. Einen neuen Stand gibt der Test ueber ein Signal hinein.

- Nach `setContent(…)` und nach `fireEvent` kommt `flush()` aus `solid-js`. Vorher zeigt das Dokument den alten Stand.
- `happy-dom` 21 zeichnet die Zahl `0` als leeren Text, und die naechste Aenderung daran wirft. Der Baustein bekommt
  seine Zahlen ohnehin als fertigen Text.

## Tests durch den Container

Den Server und seine Stoerungen beschreibt `checks` „Tests“ 4 im Skill `typescript`. Er dient nur den acht Faellen
aus `tests-ui` 4, jeder andere Test durch den Container laeuft gegen das echte Backend.

- Zeichne den Container in einem Router mit `createMemoryHistory({ initialEntries: [path] })`. Die Hilfe dafuer liegt in
  `src/routes/-test-page.tsx`, dort behandelt sie der Linter als Container.
- Nimm `createQueryClient()` der Anwendung, sonst prueft der Test andere Wiederholungen als die Seite hat.
- Fuer „kein Netz“ gehoert zu `disturb(route, 'offline')` noch `onlineManager.setOnline(false)`, sonst wartet Query nie.
- Setz `configure({ asyncUtilTimeout: 4_000 })`. `findBy` und `waitFor` geben sonst nach einer Sekunde auf, und auf
  einer ausgelasteten Maschine wird der Test wacklig.
- Starte den Server, bevor du die Uhr stellst: `vi.useFakeTimers({ shouldAdvanceTime: true })`, dann
  `await vi.advanceTimersByTimeAsync(8_000)`. Query meldet Aenderungen ueber `setTimeout(0)`: Bei ganz angehaltener Uhr
  zeichnet sich nichts neu.

## Katalog

`storybook build --output-dir .catalog` baut ihn. [`.storybook/`](../templates/.storybook/) hat eine eigene
Vite-Konfiguration nur mit dem Solid-Plugin, ohne Server und Router. `preview.tsx` laedt `src/styles/tokens.css`, der
Einstieg der Anwendung tut dasselbe.

```tsx
const meta = preview.meta({ title: 'Seiten/Bestellungen' });
const noop = (): undefined => undefined;
const show = (state: OrdersPageState) => () => <OrdersPage state={state} onAction={noop} />;

export const Loading = meta.story({ name: 'lädt', render: show(states.loading) });
```

Am Ende der Datei haengt der Compiler die Bilder an die Zustaende:

```tsx
// A state without a picture does not compile.
({
    loading: Loading,
    empty: Empty,
    noMatches: NoMatches,
    error: Failed,
    filled: Filled,
    turning: Turning,
    turnFailed: TurnFailed,
    stale: Stale,
    extreme: Extreme,
} satisfies Record<keyof typeof states, unknown>);
```

Ein Baustein ohne Aktionen bekommt auch im Bild nur `content`. Ein `onAction={noop}` lehnt der Compiler dort ab.
Ein Grundbaustein hat in `states.ts` seine Props, etwa `link: { href: '/orders/4711', children: 'Bestellung 4711' }`.
Das Bild zeichnet `<PlainLink {...states.link} onFollow={noop} />`.

Die Story eines Bausteins in `shared/` nennt ihn als `component` und traegt das Tag `autodocs`. Dann bekommt er eine
Doku-Seite mit dem Kommentar ueber der Komponente (`ui-building` 10) und ihren Props:

```tsx
const meta = preview.meta({
    title: 'Grundbausteine/Link',
    component: PlainLink,
    tags: ['autodocs'],
});
```

Die Seite baut `@storybook/addon-docs`, exakt in der Version von `storybook` und nur in `devDependencies`. Es zieht
`react-dom` nach, nur fuer den Katalog. Der Test der Bilder laesst die Seite aus.

In `tsconfig.json` steht `".storybook/*"`. Mit `".storybook"` prueft der Compiler dort nur, was eine Story importiert,
und schweigt zum Rest.

### axe und schmale Breite

`ui-look` 20 und 22 prueft `npm run check:catalog`, siehe „Bilder im Katalog“ unter `checks` im Skill `typescript`.

- Lad das Stylesheet mit dem Hintergrund von `body` auch in `preview.tsx`, sonst ist der Lauf rot.
- Dateien aus `public/`, etwa Flaggen, liefert der gebaute Katalog von selbst mit.
- `build.target` in `.storybook/vite.config.ts` bleibt stehen. Ohne ihn zeigt der gebaute Katalog unter „Dunkel“ die
  hellen Farben, und axe prueft zweimal Hell.

## Entwicklungsserver

[`vite.config.ts`](../templates/vite.config.ts) setzt `host: true` und `strictPort: true`. Mit `strictPort` allein
startet Vite 8.4 neben einem Dienst auf `127.0.0.1`, und der Browser landet je nach Adresse beim falschen. `host: true`
macht den Server im Netz des Containers erreichbar, starte ihn deshalb nur dort.

Einen zweiten Entwicklungsserver im selben Ordner lehnt Vite ab. Brauchst du ihn, etwa fuer Browsertests, starte ihn mit
`vite --bypass-lock`.
