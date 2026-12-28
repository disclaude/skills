---
name: react
version: 2
description: 'Was in React 19 anders geht als in `software-engineering` und `typescript`: Zustaende, Container mit TanStack Query, Formular mit Version, Dialog mit Base UI, Router, Fehlergrenze, Fokus, Storybook, Fallen. Vor jeder Arbeit an React-Code laden, zusammen mit den beiden. Triggers auf React, JSX, .tsx, Hook, useState, useEffect, useQuery, useMutation, TanStack Router, createServerFn, Mantine, shadcn, i18next.'
---

# react

Zusatz zu den Skills `software-engineering` und `typescript`. Lies zuerst dort die Regeln zur Aufgabe, dann hier, was
React anders macht. Ohne die beiden ist dieser Skill unvollstaendig.

## Das eine Prinzip

Eine Komponente laeuft bei **jeder** Aenderung ganz. Rechne im Rumpf aus Props und Zustand alles neu aus und heb nur
auf, was der Nutzer getan hat. Ein Effekt, der Zustand aus Props nachzieht, ist fast immer falsch.

## Werkzeuge

| Aufgabe | Festgelegt | Nicht |
|---|---|---|
| Framework | `react` und `react-dom` 19 | `forwardRef`, `useContext` |
| Bauen | `vite` mit `@vitejs/plugin-react` | React Compiler, siehe [checks](references/checks.md) |
| Daten vom Server | `@tanstack/react-query` 5 mit `useQuery` | `useEffect` mit `fetch`, `useSuspenseQuery` |
| Adressen | `@tanstack/react-router` mit Routen als Dateien, dazu `@tanstack/router-plugin` | `react-router` |
| Dialog, Menue, Tooltip, Auswahl mit Suche, ab dem ersten davon | `@base-ui/react` 1, exakt | Mantine, shadcn, Radix und UI SDK in neuen Projekten |
| Formulare | `useState`, siehe [components](references/components.md) | React Hook Form |
| Texte | Deutsch im Code | `i18next`, solange es nur eine Sprache gibt |
| Zeichnen auf dem Server | keines | TanStack Start ohne Grund in einer Decision |
| Nachweis von Cloudflare Access, nur mit TanStack Start | `jose` 6, exakt, siehe [server](references/server.md) | eigener Code fuer die Signatur, `ctx.access` |
| Linter | `eslint-plugin-react-hooks` und `@eslint-react/eslint-plugin` | `eslint-plugin-react`, es erlaubt ESLint 10 nicht |
| Bausteintests | `vitest` mit `happy-dom` und `@testing-library/react` | |
| Datum | `<input type="date">` | ein Paket fuer einen Kalender |
| Katalog | `storybook` 11 mit `@storybook/react-vite` und `@storybook/addon-docs` | eigene Seiten in MDX |
| Bilder im Katalog pruefen | `axe-core` mit `@playwright/test`, siehe `checks` im Skill `typescript` | `@storybook/addon-a11y` |

Base UI bringt Verhalten ohne Aussehen, das Aussehen kommt aus deinen Tokens. Probier nach jedem Update jeden Dialog mit
der Tastatur im Browser. Die Doku zur installierten Version liegt unter `node_modules/@base-ui/react/docs/`. Solid nutzt
dafuer UI SDK, die Namen der Teile sind andere.

Ein bestehendes Repo bleibt bei seiner UI-Bibliothek, etwa Mantine. Misch keine zwei.

## Abweichungen von `software-engineering`

| `software-engineering` | In React |
|---|---|
| Baustein aus `ui-building` | gleich. `const { state, onAction } = props` ist erlaubt. |
| Zustaende der Seite | `switch` mit `return` je Fall |
| `now` als Parameter | `new Date(query.dataUpdatedAt)` |
| Serverdaten nicht kopieren | gilt ohne Ausnahme, Query 5 braucht keine Kopie |
| Ausnahme beim Zeichnen | Je Bereich ein `CatchBoundary`, sonst verschwindet die ganze Seite |

## Details

| Thema | Datei | Lesen bei |
|---|---|---|
| **Bausteine** | [`references/components.md`](references/components.md) | Komponente, Zustand, Liste, Formular, Effekt, Dialog, Link, Fokus, Auswahl mit Suche, Datum |
| **Daten** | [`references/queries.md`](references/queries.md) | Container, Abfrage, Speichern, Route, Fehlergrenze, 401, Neuladen, neue Version |
| **Pruefung** | [`references/checks.md`](references/checks.md) | neuem Projekt, ESLint, Bausteintest, Katalog, langsamer Seite |
| **Server** | [`references/server.md`](references/server.md) | TanStack Start, `createServerFn`, Cloudflare Access |
| **Fallen** | [`references/pitfalls.md`](references/pitfalls.md) | jeder Aenderung an React-Code |

## Vorlagen

Sie ergaenzen die Vorlagen aus `typescript`. `tsconfig.json` und `vitest.config.ts` ersetzen die dortigen in einem
Projekt ohne Worker.

| Datei | Zweck |
|---|---|
| [`tsconfig.json`](templates/tsconfig.json) | JSX fuer React, prueft auch `.storybook/` |
| [`vite.config.ts`](templates/vite.config.ts) | Routen aus Dateien, belegter Port bricht ab |
| [`src/query-client.ts`](templates/src/query-client.ts) | meldet sich auch ohne Netz, ohne Wiederholungen, raeumt nach 401 auf |
| [`src/session/queries.ts`](templates/src/session/queries.ts) | wer angemeldet ist, Speichern nach neuer Anmeldung |
| [`src/focus-title.ts`](templates/src/focus-title.ts) | Fokus auf die Ueberschrift, nach einem Seitenwechsel von selbst |
| [`src/shared/plain-link/PlainLink.tsx`](templates/src/shared/plain-link/PlainLink.tsx) | echter Link ohne Router |
| [`vitest.config.ts`](templates/vitest.config.ts) | Bausteintests in `happy-dom` |
| [`.storybook/`](templates/.storybook/) | Katalog mit Hell und Dunkel, schmaler, Handy- und Fensterbreite, ohne Routen |

Alle Beispiele stammen aus dem erfundenen Projekt `acme/shop`.
