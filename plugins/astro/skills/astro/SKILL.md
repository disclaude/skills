---
name: astro
version: 2
description: 'Was in Astro 7 anders geht als in `software-engineering` und `typescript`: wann Astro, Bausteine, Inhalte als Sammlungen, Sprachen, Inseln mit Solid, Formular mit Worker, Content Security Policy, Test der Seite, Fallen. Vor jeder Arbeit an Astro-Code laden, zusammen mit den beiden, fuer Inseln auch `solid`. Triggers auf Astro, .astro, Website, Landingpage, Content Collection, client:load, hreflang, Sitemap, Playwright.'
---

# astro

Zusatz zu den Skills `software-engineering` und `typescript`. Lies zuerst dort die Regeln zur Aufgabe, dann hier, was
Astro anders macht. Ohne die beiden ist dieser Skill unvollstaendig. Fuer eine Insel gilt dazu `solid`.

## Das eine Prinzip

Eine Seite wird **beim Bau** gezeichnet und kommt als HTML ohne JavaScript an. Nur eine Insel laeuft im Browser. Was der
Bau weiss, rechnet er aus. Was erst der Besucher weiss, gehoert in eine Insel oder in den Worker.

## Wann Astro

| Die Seite | Nimm |
|---|---|
| ist oeffentlich, wird vor allem gelesen, ist fuer alle gleich | Astro |
| liegt hinter einer Anmeldung oder zeigt jedem etwas anderes | `react` oder `solid` |
| ist reine Dokumentation | Starlight, das auf Astro aufsetzt |

Beispiel: Der oeffentliche Laden mit Produktseiten ist Astro. Die Liste der Bestellungen fuer Mitarbeiter ist eine
eigene Anwendung.

## Werkzeuge

| Aufgabe | Festgelegt | Nicht |
|---|---|---|
| Framework | `astro` 7, `output` bleibt `static` | Adapter ohne Grund in einer Decision |
| Inseln | `@astrojs/solid-js` 8 mit Solid 2 | ein zweites Framework im selben Projekt |
| Typen in `.astro` | `astro check` | `tsc`, es kennt die Dateien nicht |
| Aussehen und Linter | `eslint-plugin-astro` 3 | `prettier` mit `prettier-plugin-astro` |
| CSS | Tokens und `<style>` in der `.astro`-Datei | Tailwind in neuen Projekten |
| Server | ein Cloudflare Worker neben der Seite, siehe `typescript` | Endpunkte in `src/pages/` |
| Katalog | eine zweite Astro-Seite, siehe [checks](references/checks.md) | `@storybook-astro/framework`, es nimmt Solid 2 nicht |
| Browsertest | `@playwright/test` im offiziellen Image derselben Version | |
| Bilder im Katalog pruefen | `axe-core` mit `@playwright/test`, siehe [checks](references/checks.md) | |
| Sitemap | `@astrojs/sitemap` | |

Heb Astro und seine Pakete gemeinsam mit `npx @astrojs/upgrade` und schreib die Versionen danach exakt fest.

## Abweichungen von `software-engineering`

| `software-engineering` | In Astro |
|---|---|
| Baustein aus `ui-building` | gleiche Ordner und Namen, `ProductCard.astro` statt `.tsx`. Eine eigene CSS-Datei entfaellt, das Aussehen steht in `<style>`. |
| Container laedt | Die Datei in `src/pages/`. Nur sie liest ueber `queries.ts` Sammlungen und startet Inseln. |
| Baustein meldet Aktion und Klick auf einen Link | Nur in der Insel. Eine `.astro`-Datei enthaelt gewoehnliche Links, der Browser folgt ihnen selbst. |
| Vier Zustaende beim Laden | Nur in der Insel. Beim Bau ist alles da, oder der Bau scheitert. |
| Abgelaufene Sitzung und neue Version (`ui-forms` 21, `ui-data` 16) | Entfaellt. Niemand ist angemeldet, und jeder Klick auf einen Link laedt die neue Seite. |
| Test durch den Container mit einem HTTP-Server | Entfaellt bei einer Insel, die nur sendet. Die verlorene Antwort prueft der Browsertest gegen den echten Worker, siehe [checks](references/checks.md). |

## Details

| Thema | Datei | Lesen bei |
|---|---|---|
| **Bausteine** | [`references/components.md`](references/components.md) | `.astro`-Datei, CSS, Bild, Skript |
| **Inhalte und Sprachen** | [`references/content.md`](references/content.md) | Sammlung, neue Seite, Adresse, Uebersetzung |
| **Inseln und Server** | [`references/islands.md`](references/islands.md) | allem, was im Browser laeuft, Formular, Worker |
| **Pruefung** | [`references/checks.md`](references/checks.md) | neuem Projekt, ESLint, Katalog, Test der Seite, Browsertest |
| **Fallen** | [`references/pitfalls.md`](references/pitfalls.md) | jeder Aenderung an Astro-Code |

Was in Titel, Beschreibung und strukturierten Daten stehen soll, sagt der Skill `seo`, falls vorhanden. Datensaetze, die
ein Agent in Git pflegt und keine Website zeigt, regelt der Skill `typed-markdown`, falls vorhanden.

## Vorlagen

Sie ergaenzen die Vorlagen aus `typescript`. `tsconfig.json` ersetzt die dortige, `wrangler.jsonc` bekommt nur `assets`
dazu, siehe [islands](references/islands.md). `test-server.ts` braucht nur eine Insel, die auch laedt.

| Datei | Zweck |
|---|---|
| [`astro.config.ts`](templates/astro.config.ts) | statisch, Adressen mit `/` am Ende, Content Security Policy |
| [`tsconfig.json`](templates/tsconfig.json) | Typen von Astro, JSX fuer Solid |
| [`public/_headers`](templates/public/_headers) | was die Policy im `<meta>` nicht kann |
| [`src/shared/json-ld/JsonLd.astro`](templates/src/shared/json-ld/JsonLd.astro) | strukturierte Daten ohne Ausbruch aus dem Tag |
| [`checks/site/site.test.ts`](templates/checks/site/site.test.ts) | Links, Sprachen, Titel, Policy und Sitemap der gebauten Seite |
| [`playwright.config.ts`](templates/playwright.config.ts), [`checks/browser/order.test.ts`](templates/checks/browser/order.test.ts) | Browsertest einer Insel gegen Worker und D1, als Muster fuer deine |
| [`catalog/`](templates/catalog/) | Katalog mit Hell und Dunkel, schmaler, Handy- und Fensterbreite. Er erwartet `src/styles/base.css`. |

Alle Beispiele stammen aus dem erfundenen Projekt `acme/shop`.
