---
name: solid
version: 2
description: 'Was in Solid 2 anders geht als in `software-engineering` und `typescript`: Komponenten laufen einmal, Zustand, Listen, Container mit Solid Query, Formular mit Version, Dialog mit UI SDK, Fokus, Storybook, Fallen. Vor jeder Arbeit an Solid-Code laden, zusammen mit den beiden. Triggers auf Solid, SolidJS, solid-js, createSignal, createMemo, createEffect, createStore, Show, For, solid-query, solid-router, "aktualisiert sich nicht".'
---

# solid

Zusatz zu den Skills `software-engineering` und `typescript`. Lies zuerst dort die Regeln zur Aufgabe, dann hier, was
Solid anders macht. Ohne die beiden ist dieser Skill unvollstaendig. Solid als Insel in Astro steht im Skill `astro`.

## Das eine Prinzip

Eine Komponente laeuft **einmal**. Danach aktualisiert sich nur, was im JSX, in `createMemo` oder im ersten Teil von
`createEffect` gelesen wird. Was du ausserhalb davon liest, bleibt auf dem ersten Wert stehen.

## Werkzeuge

| Aufgabe | Festgelegt | Nicht |
|---|---|---|
| Framework | `solid-js` und `@solidjs/web` 2 | 1.x in neuen Projekten |
| Bauen | `vite` mit `@solidjs/vite-plugin` | `vite-plugin-solid`, der alte Name |
| Daten vom Server | `@tanstack/solid-query` 6 | `latest`, das ist noch 5 fuer Solid 1 |
| Adressen | `@tanstack/solid-router` 2 | `latest`, das ist noch 1 fuer Solid 1 |
| Dialog, Menue, Tooltip, Auswahl mit Suche, ab dem ersten davon | `@ui-sdk/solid` und `@ui-sdk/core`, exakt, beide gleich | selbst gebaute Tastatur- und Fokuswege |
| Zeichnen auf dem Server | keines | TanStack Start ohne Grund in einer Decision |
| Linter | `eslint-plugin-solid` mit `configs/v2-strict` | `configs/typescript`, es kennt Solid 2 nicht |
| Bausteintests | `vitest` mit `happy-dom` und `@solidjs/testing-library` 1 | `latest`, das ist noch 0.8 |
| Katalog | `storybook` 11 mit `storybook-solidjs-vite` und `@storybook/addon-docs` | eigene Seiten in MDX |
| Bilder im Katalog pruefen | `axe-core` mit `@playwright/test`, siehe `checks` im Skill `typescript` | `@storybook/addon-a11y` |

Query, Router und Testing Library fuer Solid 2 gibt es nur als Vorabversion. Schreib sie exakt fest, etwa
`6.0.0-rc.7`, und heb sie einzeln.

`solid-js` bringt sein Nachschlagewerk mit: `node_modules/solid-js/CHEATSHEET.md` und die Skills daneben. Lies dort
nach, bevor du eine Funktion aus dem Gedaechtnis schreibst.

UI SDK ist Beta, etwa `0.1.0-beta.26`, und hat Fehler, von denen die teuersten nichts melden. Heb die Version einzeln
und probier danach jeden Dialog mit der Tastatur im Browser. Die Doku zur installierten Version liegt unter
`node_modules/@ui-sdk/solid/docs/llms.txt`.

## Abweichungen von `software-engineering`

| `software-engineering` | In Solid |
|---|---|
| Baustein aus `ui-building` | gleich, nur `class` statt `className`. Das `? :` im JSX aus dem Beispiel dort gilt auch hier. |
| Zustaende der Seite | `<Switch>` mit `<Match>` im JSX, nie ein `switch` mit `return` |
| `now` als Parameter | `new Date(query.dataUpdatedAt)` im `createDeferred` des Containers, kein `new Date()` |
| Eigene Anzeige neben Serverdaten | `query.data` nur in `createDeferred`, sonst haelt ein Neulesen Knoepfe und Dialoge fest |
| Serverdaten nicht kopieren | gilt, mit einer Kopie an fester Stelle: `select: fresh` in `queries.ts` |
| Ausnahme beim Zeichnen | Je Bereich ein `<Errored>`, sonst steht die ganze Seite still |

## Details

| Thema | Datei | Lesen bei |
|---|---|---|
| **Bausteine** | [`references/components.md`](references/components.md) | Komponente, Props, Zustand, Liste, Formular, Dialog, Link, Fokus, Auswahl mit Suche, Datum |
| **Daten** | [`references/queries.md`](references/queries.md) | Container, Abfrage, Speichern, Schluessel, 401, Neuladen, neue Version |
| **Pruefung** | [`references/checks.md`](references/checks.md) | neuem Projekt, ESLint, Bausteintest, Katalog |
| **Fallen** | [`references/pitfalls.md`](references/pitfalls.md) | jeder Aenderung an Solid-Code, „aktualisiert sich nicht“ |

## Vorlagen

Sie ergaenzen die Vorlagen aus `typescript`. `tsconfig.json` und `vitest.config.ts` ersetzen die dortigen in einem
Projekt ohne Worker.

| Datei | Zweck |
|---|---|
| [`tsconfig.json`](templates/tsconfig.json) | JSX von `@solidjs/web`, prueft auch `.storybook/` |
| [`vite.config.ts`](templates/vite.config.ts) | belegter Port bricht ab |
| [`src/query-client.ts`](templates/src/query-client.ts) | meldet sich auch ohne Netz, ohne Wiederholungen, raeumt nach 401 auf |
| [`src/session/queries.ts`](templates/src/session/queries.ts) | wer angemeldet ist, Speichern nach neuer Anmeldung |
| [`src/focus-title.ts`](templates/src/focus-title.ts) | Fokus auf die Ueberschrift, nach einem Seitenwechsel von selbst |
| [`src/shared/plain-link/PlainLink.tsx`](templates/src/shared/plain-link/PlainLink.tsx) | echter Link ohne Router |
| [`vitest.config.ts`](templates/vitest.config.ts) | Bausteintests in `happy-dom` |
| [`.storybook/`](templates/.storybook/) | Katalog mit Hell und Dunkel, schmaler, Handy- und Fensterbreite, ohne Server |

Alle Beispiele stammen aus dem erfundenen Projekt `acme/shop`.
