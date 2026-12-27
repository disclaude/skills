# Inhalte und Sprachen

## Sammlungen

**1. Schreib Fakten einmal je Produkt und Texte einmal je Sprache.** Sonst steht der Preis zweimal da und stimmt nur
einmal.

```ts
// Facts once per product, texts once per language: teapot.yaml, teapot/de.md, teapot/en.md.
const products = defineCollection({
    loader: glob({ base: './src/content/products', pattern: '*.yaml' }),
    schema: ({ image }) => productFactsSchema(image()),
});

const productTexts = defineCollection({
    loader: glob({ base: './src/content/product-texts', pattern: '*/*.md' }),
    schema: productTextSchema,
});
```

Pruefung: Review. Preis, Datum oder Bild in einer Sprachdatei ist ein Befund.

**2. Lies Inhalte mit `z.strictObject` aus `zod`.** Die Dateien gehoeren dir, ein unbekanntes Feld ist ein Tippfehler.

```ts
export const productTextSchema = z.strictObject({
    name: z.string().min(1),
    summary: z.string().min(1).max(160),
    imageAlt: z.string().min(1),
    address: z.string().regex(/^[a-z0-9]+(-[a-z0-9]+)*$/),
});
```

- Mit `z.object` faellt `prcie: 4900` still weg.
- Nenn kein Feld `slug`. Astro nimmt es als Kennung des Eintrags, zwei gleiche ueberschreiben sich ohne Meldung.
- Das Schema liegt in `product/schema.ts`, nicht in `content.config.ts`. So liest es auch ein Test ohne Astro.

Pruefung: Der Bau scheitert an einem fremden Feld.

**3. Lies Sammlungen nur in `queries.ts`, sortier dort und brich bei Fehlendem ab.** Die Reihenfolge von
`getCollection` ist nicht festgelegt. Ein falscher Ordner oder ein toter Verweis ergibt nur eine Zeile im Log, der Bau
bleibt gruen.

```ts
export const loadText = async (id: string, locale: Locale) => {
    const texts = await getCollection('productTexts');
    const text = texts.find(entry => entry.id === `${id}/${locale}`);
    if (text === undefined) {
        throw new Error(`There is no text ${id}/${locale}.md.`);
    }
    return (await render(text)).Content;
};
```

`loadProducts` gibt einen eigenen Typ `Product` zurueck, `model.ts` macht daraus den Anzeige-Typ.
Pruefung: Linter, `astro:content` in einer View ist rot.

## Adressen und Sprachen

**4. Halt jede Adresse in einer Tabelle und bau alle festen Seiten aus einer Route.** Nimm nicht `i18n` aus
`astro.config.ts`: Es kennt nur den Anfang der Adresse und macht aus `produkte` nicht `products`.

```ts
const PAGES = {
    home: { de: '/', en: '/en/' },
    products: { de: '/produkte/', en: '/en/products/' },
    imprint: { de: '/impressum/' },
} as const satisfies Record<string, Addresses>;
```

```astro
export const getStaticPaths = () =>
    PAGE_KEYS.flatMap(page =>
        LOCALES.flatMap(locale => {
            const address = addressesOf(page)[locale];
            // "/" is no path at all, "/en/products/" is "en/products".
            const path = address?.slice(1, -1) || undefined;
            return address === undefined ? [] : [{ params: { path }, props: { page, locale } }];
        }));
```

Die Datei heisst `src/pages/[...path].astro`. Ohne `i18n` ist `Astro.currentLocale` `undefined`, `locale` kommt ueber
die Props. Fehlt eine Uebersetzung, gibt es die Seite in dieser Sprache nicht, und Links fuehren zur deutschen.
Pruefung: Review. Eine ausgeschriebene Adresse in einer View ist ein Befund, ausser auf `404.astro`.

**5. Leg die festen Woerter nach `src/i18n/copy/` und gib einer Insel nur ihre.** Die Vorlage nach `ui-components` 6 ist
`de.ts`, ihr Typ gilt fuer jede andere Sprache.

```ts
/** German is the template. A text missing in another language does not compile. */
export type Copy = typeof de;

const COPIES = { de, en } as const satisfies Record<Locale, Copy>;

export const copyOf = (locale: Locale): Copy => COPIES[locale];
```

Eine `.astro`-Datei ruft `copyOf(locale)`, eine Insel bekommt ihre Woerter als Prop. Ruft sie `copyOf` selbst, laedt der
Browser alle Texte aller Sprachen.
Pruefung: Der Compiler, fuer Inseln das Review.

**6. Nenn im Kopf jeder Seite sie selbst und ihre anderen Sprachen, mit ganzer Adresse.**

```astro
        {own === undefined && <meta name="robots" content="noindex" />}
        {own !== undefined && <link rel="canonical" href={absolute(own)} />}
        {versions.map(({ to, path }) => (
            <link rel="alternate" hreflang={to} href={absolute(path)} />
        ))}
        {fallback !== undefined && (
            <link rel="alternate" hreflang="x-default" href={absolute(fallback)} />
        )}
```

Das steht einmal im Layout, `versions` kommt aus der Tabelle. Nur `404.astro` hat keine eigene Adresse.
Pruefung: [`site.test.ts`](../templates/checks/site/site.test.ts), die Sprachen muessen sich gegenseitig nennen.

**7. Form ein Datum ohne Uhrzeit mit `timeZone: 'UTC'`.** `2026-12-01` im Kopf einer Markdown-Datei wird Mitternacht
UTC. In New York steht dort sonst der 30. November.
Pruefung: Test der Uebersetzung in `model.ts`.
