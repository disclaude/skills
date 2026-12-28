# Bausteine

**1. Nenn den Typ der Props genau `Props`.** Astro erkennt sie nur an diesem Namen. Heisst der Typ `CardProps`, nimmt
der Compiler beim Aufruf alles an, ohne Meldung.

```astro
---
import { Image } from 'astro:assets';

import type { ProductCardContent } from './types.ts';

type Props = { readonly content: ProductCardContent };

const { content } = Astro.props;
---

<article class="product-card">
    <Image src={content.image} alt={content.imageAlt} width={600} />
    <h2><a href={content.href}>{content.name}</a></h2>
    <p>{content.summary}</p>
    <p class="price">{content.price}</p>
</article>
```

Pruefung: `astro check` fuer den Inhalt, Review fuer den Namen.

**2. Schreib das Aussehen in `<style>` derselben Datei, nur mit Tokens.** Es gilt nur fuer Elemente, die in dieser Datei
stehen. Fremdes erreichst du so:

| Ziel | Weg |
|---|---|
| Text aus Markdown | `.text :global(h2)`, mit einer eigenen Klasse davor |
| Eine Insel | eigene Datei `order-form.css`, importiert in der `.tsx` |
| Ein anderer Baustein | gar nicht. Den Abstand setzt der Aufrufer mit `gap`. |

Eine Klasse, die du einem Baustein als Prop gibst, kommt an, ihr Aussehen nicht.
Pruefung: `styles.test.ts` aus `typescript` liest auch `<style>`. Eine wirkungslose Regel findet nur das Review am Bild.

**3. Schreib `{' '}` auch in `.astro`, wo ein Zeilenumbruch neben einem Wort-Element oder einem Wert steht.** Astro 7
entfernt solche Umbrueche wie JSX.

```astro
<p>
    {words.home.intro}{' '}
    <a href={linkTo('products', locale)}>{words.home.all}</a>
</p>
```

Pruefung: Linter mit `LOST_SPACE` aus `typescript`.

**4. Leg Bilder nach `src/assets/` und zeig sie mit `<Image>`.** Es rechnet sie klein, setzt Breite und Hoehe und bricht
den Bau ohne `alt`. Das groesste Bild am Anfang der Seite bekommt `priority`.
In `states.ts` steht ein Bild als Objekt, denn einen Import von `.png` kann `node --test` nicht lesen:

```ts
const image = { src: '/samples/teapot.png', width: 1200, height: 900, format: 'png' } as const;
```

Die Datei dazu liegt in `catalog/public/samples/`. Direkt in `catalog/public/` beginnt die gebaute Adresse mit `//`, und
das Bild fehlt.
Pruefung: Der Bau, fuer den Katalog das Review am Bild.

**5. Nimm fuer Bedienung zuerst HTML, dann ein `<script>`, zuletzt eine Insel.**

| Bedarf | Mittel |
|---|---|
| Auf- und Zuklappen, Menue, Rueckfrage | `<details>`, `popover`, `<dialog>` |
| Wenige Zeilen ohne eigenen Zustand | `<script>` ohne Attribute, Astro buendelt es |
| Zustand, Antworten vom Server | Insel, siehe [islands](islands.md) |

Kein `is:inline` und kein `define:vars`: Astro buendelt und prueft solche Skripte nicht, und `<style define:vars>`
erzeugt `style`-Attribute, die die Content Security Policy sperrt. Werte gehen als `data-`Attribut ans Element.
Beispiel: Die Sprachwahl ist ein Link, keine Insel.
Pruefung: Linter fuer beide Attribute, Review jeder neuen Insel.

**6. Schreib nie mit `set:html`.** Es maskiert nichts. Text mit Auszeichnung kommt aus Markdown, strukturierte Daten
schreibt [`JsonLd.astro`](../templates/src/shared/json-ld/JsonLd.astro).
Beispiel: Steht `</script>` in einer Beschreibung, endet das Tag dort, und der Rest laeuft als Skript.
Pruefung: Linter, einzige Ausnahme ist `JsonLd.astro`.

**7. Gib einem Grundbaustein (`ui-building` 9) seinen Text als Prop `label`, wenn er ein Link oder Knopf ist.** Mit
`<slot />` meldet der Linter ein Bedienelement ohne Namen, denn er sieht nicht, was hineinkommt.

```astro
---
/** A link that looks like a button. Changes nothing. For actions use `Button`. */
type Props = { readonly href: string; readonly label: string };

const { href, label } = Astro.props;
---

<a class="button-link" href={href}>{label}</a>
```

Ein Grundbaustein in einer Insel nimmt `children`, siehe `solid`.
Pruefung: Linter mit `astro/jsx-a11y/control-has-associated-label`.
