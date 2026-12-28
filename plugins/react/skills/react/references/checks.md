# Pruefung

## ESLint

Ergaenz `eslint.config.js` aus dem Skill `typescript`. Alle Regeln laufen mit `--max-warnings 0`, eine Warnung ist also
rot.

```js
import react from '@eslint-react/eslint-plugin';
```

```js
import hooks from 'eslint-plugin-react-hooks';
```

Anstelle von `BANNED`:

```js
const BANNED = [
    { name: 'node:test', importNames: ['mock'], message: 'No mocks.' },
    {
        name: 'react',
        importNames: ['memo', 'useCallback', 'useMemo'],
        message: 'Measure first and write the number next to the exception.',
    },
    {
        name: 'react',
        importNames: ['createContext'],
        message: 'Pass it as a prop. A store for the whole app needs a decision.',
    },
];
```

Vor den Block fuer die Views:

```js
    {
        files: ['**/*.tsx'],
        extends: [
            react.configs['strict-type-checked'],
            react.configs['disable-conflict-eslint-plugin-react-hooks'],
            hooks.configs.flat['recommended-latest'],
        ],
    },
```

Der gebaute Katalog `.catalog/` gehoert in die erste Zeile unter `ignores` und in `.gitignore`.

| Paket | Faengt |
|---|---|
| `eslint-plugin-react-hooks`, `recommended-latest` | Hook in einer Bedingung, fehlende Abhaengigkeit, Zustand im Effekt gesetzt, Ref beim Zeichnen gelesen |
| `@eslint-react`, `strict-type-checked` | fehlender `key`, Platz als `key`, gezeichnete `0`, `forwardRef` |

Schalt `exhaustive-deps` nicht ab. Fehlt eine Abhaengigkeit mit Absicht, gehoert der Code meist in einen Handler.

## Langsame Seite

Miss zuerst mit dem Profiler der React-Entwicklerwerkzeuge. 100 Bestellzeilen zeichnen sich im Entwicklungsbau in rund
6 ms neu. Zeig lieber weniger Zeilen, bevor du `memo` oder `useMemo` nimmst. Eine Ausnahme nennt die gemessene Zahl:
`// eslint-disable-next-line no-restricted-imports -- 2,000 rows, 180 ms`.

## Bausteintests

Werkzeug ist Vitest mit `happy-dom`, siehe [`vitest.config.ts`](../templates/vitest.config.ts). Dazu kommt
`@testing-library/react`. Einen neuen Stand gibt der Test mit `rerender` hinein.

- Schreib `afterEach(cleanup)` in jede Testdatei. Ohne `globals` raeumt Testing Library nicht auf, und der naechste Test
  findet zwei Formulare.

## Tests durch den Container

Den Server und seine Stoerungen beschreibt `checks` „Tests“ 4 im Skill `typescript`. Er dient nur den acht Faellen
aus `tests-ui` 4, jeder andere Test durch den Container laeuft gegen das echte Backend.

- Zeichne die echte Route mit `createShopRouter(createMemoryHistory({ initialEntries: [path] }))`. Die Hilfe dafuer
  liegt in `src/routes/-test-page.tsx`: Dateien mit `-` am Anfang haelt der Router nicht fuer Routen, und der Linter
  behandelt sie als Container.
- Nimm `createQueryClient()` der Anwendung, sonst prueft der Test andere Wiederholungen als die Seite hat.
- Fuer „kein Netz“ gehoert zu `disturb(route, 'offline')` noch `onlineManager.setOnline(false)`, sonst wartet Query nie.
- Setz `configure({ asyncUtilTimeout: 4_000 })`. `findBy` und `waitFor` geben sonst nach einer Sekunde auf, und auf
  einer ausgelasteten Maschine wird der Test wacklig.
- Starte den Server, bevor du die Uhr stellst: `vi.useFakeTimers({ shouldAdvanceTime: true })`, dann
  `await vi.advanceTimersByTimeAsync(8_000)`. Query meldet Aenderungen ueber `setTimeout(0)`: Bei ganz angehaltener Uhr
  zeichnet sich nichts neu.

## Katalog

`storybook build --output-dir .catalog` baut ihn. [`.storybook/`](../templates/.storybook/) hat eine eigene
Vite-Konfiguration ohne Router. `preview.tsx` laedt `src/styles/tokens.css`, `src/main.tsx` tut dasselbe.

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

Die Seite baut `@storybook/addon-docs`, exakt in der Version von `storybook` und nur in `devDependencies`. Der Test der
Bilder laesst sie aus.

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
