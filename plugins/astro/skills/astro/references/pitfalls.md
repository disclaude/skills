# Fallen

## Der Bau bleibt gruen

- Toter Link, einseitige Sprachversion, doppelter Titel: Astro prueft nichts davon. Dafuer gibt es `site.test.ts`.
- Leere Sammlung, weil `base` falsch geschrieben ist: nur eine Warnung.
- `reference('products')` auf einen fehlenden Eintrag: eine Zeile mit `ERROR`, der Bau endet mit Exit 0, `getEntry` gibt
  `undefined`.
- Zwei Dateien fuer dieselbe Adresse: Astro nimmt eine und warnt. `prerenderConflictBehavior: 'error'` bricht ab.

## Kennungen

- Aus `Anna B.md` wird `anna-b`. Vergleich eine Kennung nie mit dem Dateinamen.

## Insel

- `window`, `document` oder `localStorage` im Rumpf bricht den Bau. Lies sie in einem Handler oder in `onSettled`. Nur
  mit `client:only` geht es im Rumpf.
- Vor dem Start der Insel schickt ein Klick das nackte Formular ab. Ein Browsertest wartet deshalb, bis am
  `astro-island` das Attribut `ssr` weg ist.

## Werkzeuge

- Der Katalog braucht einen eigenen Projektordner. Mit `--config` im selben Ordner ueberschreibt sein Bau `.astro/`, und
  der Linter haelt danach jeden Inhalt fuer `any`.
- `astro check` erzeugt die Typen der Sammlungen selbst, ESLint nicht. Ruf vorher `astro sync` auf.
- Ein nicht geschlossenes Tag bricht den Bau, etwa `<p>` ohne `</p>`.

## Bestand

- Astro 5 und aelter: `type: 'content'`, `entry.slug`, `entry.render()`, `Astro.glob()` und `src/content/config.ts` gibt
  es nicht mehr. Es heisst `loader`, `entry.id`, `render(entry)`, `import.meta.glob()` und `src/content.config.ts`.
- `output: 'hybrid'` gibt es nicht mehr. `static` erlaubt `prerender = false` an einzelnen Seiten.
- `z` aus `astro:content` ist veraltet.
- Ein bestehendes Projekt mit Tailwind bleibt dabei. Misch kein zweites System dazu.
