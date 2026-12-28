---
name: typescript
version: 2
description: 'Was in TypeScript anders geht als in `software-engineering`, im Browser und im Cloudflare Worker: Zod, ESLint auch fuer das Aussehen, Unions, readonly, Lesen an der Grenze, UUIDv7, Tests, Fallen. Vor jeder Arbeit an TypeScript-Code laden, zusammen mit `software-engineering`. Triggers auf TypeScript, .ts, .tsx, tsconfig, ESLint, Prettier, Schema, null, undefined, any, package.json, Vitest, node:test, wrangler, D1, CSS, Kontrast.'
---

# typescript

Zusatz zum Skill `software-engineering`. Lies zuerst dort die Regeln zur Aufgabe, dann hier, was TypeScript anders
macht. Ohne `software-engineering` ist dieser Skill unvollstaendig. Was nur React, Solid oder Astro betrifft, steht
in deren Skill.

## Werkzeuge

| Aufgabe | Festgelegt | Nicht |
|---|---|---|
| Compiler | `typescript` 6.0, nur zur Pruefung (`noEmit`) | 7, solange `typescript-eslint` es ablehnt |
| Schema an der Grenze | `zod` 4, in kleinen Skripten im Browser `zod/mini` | eigene Pruefer, `as` |
| Neue Kennung | `newId(now)` aus `wire/new-id.ts` | `crypto.randomUUID()`, es ist Version 4 |
| Linter | `eslint` mit `typescript-eslint`, `strictTypeChecked` | `recommended`, es sieht keine vergessenen Promises |
| Aussehen | `eslint --fix` mit `@stylistic/eslint-plugin` | `prettier`, es zieht drei Argumente wieder zusammen |
| Bedienbarkeit | `eslint-plugin-jsx-a11y-x`, `strict` | `eslint-plugin-jsx-a11y`, es erlaubt ESLint 10 nicht |
| Tests reiner Funktionen | `node --test`, `node:assert/strict` | ein zweites Werkzeug dafuer |
| Bausteintests in `.tsx` | `vitest` mit `happy-dom` | `node --test`, es fuehrt kein `.tsx` aus |
| Bilder im Katalog, siehe [checks](references/checks.md) | `axe-core` mit `@playwright/test` | die Addons von Storybook |
| Telefonnummern, ab dem ersten Feld dafuer | `libphonenumber-js` | ein eigenes Muster |
| Flaggen, ab dem ersten Land | `country-flag-icons`, nur die SVG-Dateien | Emoji, Bilder von einem fremden Dienst |
| Tests im Worker | `vitest` mit `@cloudflare/vitest-plugin` | `@cloudflare/vitest-pool-workers`, umbenannt |
| Pakete | `npm`, `save-exact=true` | Bereiche wie `^4.6` |

- Nimm eine Bibliothek erst auf, wenn der erste Vorgang sie braucht.
- Bau und teste ueber den Befehl des Repos, nicht mit einem eigenen Aufruf von `npm`.
- Ein bestehendes Repo bleibt bei dem, was es nutzt, etwa `pnpm`.

## Abweichungen von `software-engineering`

| `software-engineering` | In TypeScript |
|---|---|
| Datentypen unveraenderlich | `type` mit `readonly` an jedem Feld. Kein `interface`, keine Klasse fuer Daten. |
| Listen unveraenderlich nach aussen | `readonly Order[]`, `ReadonlyMap`, `ReadonlySet` |
| Fehlender Wert | `undefined`. `null` gibt es nur in JSON und D1, siehe [boundary](references/boundary.md). |
| Benannter Fehler | Eine Union mit `kind`. Exceptions bleiben fuer Unerwartetes. |
| Jeder Fall behandelt | `switch` ohne `default`, geprueft vom Linter |
| Eigene Typen fuer Fachwerte | Zod-Schema mit `brand`, der Compiler haelt die Kennungen auseinander |
| Schichten sind eigene Klassen | Eigene Dateien je Fachgebiet: `route.ts`, `access.ts`, `usecase.ts`, `rules.ts`, `repository.ts`, zum Lesen durch andere Fachgebiete `lookup.ts` |
| Drei Argumente je eines pro Zeile | Der Linter stellt es selbst her, siehe [checks](references/checks.md). |

Das Unterscheidungsfeld heisst `kind` bei Zustaenden und Ergebnissen, `type` bei Aktionen.

## Details

| Thema | Datei | Lesen bei |
|---|---|---|
| **Typen** | [`references/types.md`](references/types.md) | Union, Zustand, Ergebnis, Kennung, Beispieldaten |
| **Grenze** | [`references/boundary.md`](references/boundary.md) | Antwort, Eingabe, Adresse, D1, neuer Datensatz, kleines Skript |
| **Speichern** | [`references/saving.md`](references/saving.md) | Formular, Version, Konflikt, neue Kennung, spaete Antwort, abgelaufene Sitzung |
| **Felder** | [`references/fields.md`](references/fields.md) | Suche in einer Auswahl, Geld, IBAN, Land, Flagge, Telefon, Datum, Datei hochladen |
| **Sicherheit** | [`references/security.md`](references/security.md) | im Worker: Anmeldung, Sitzung, Passwort, Anfrage von anderer Seite, Datei oder Adresse vom Nutzer |
| **Pruefung** | [`references/checks.md`](references/checks.md) | neuem Projekt, neuer Regel, neuem Ordner, Aussehen, Test, Bestand |
| **Fallen** | [`references/pitfalls.md`](references/pitfalls.md) | jeder Aenderung an TypeScript-Code |

## Vorlagen

Lauffaehiger Code unter [`templates/`](templates/). Kopier ihn in ein neues Projekt an denselben Pfad. Die Versionen in
`package.json` hebst du dabei auf den neuesten Stand, `typescript` nur, soweit `typescript-eslint` es erlaubt.

| Datei | Zweck |
|---|---|
| [`package.json`](templates/package.json), [`.npmrc`](templates/.npmrc) | exakte Versionen, Befehle |
| [`tsconfig.base.json`](templates/tsconfig.base.json) | gemeinsame Optionen |
| [`tsconfig.json`](templates/tsconfig.json), [`tsconfig.worker.json`](templates/tsconfig.worker.json) | Browser und Worker getrennt |
| [`eslint.config.js`](templates/eslint.config.js) | Unveraenderlichkeit, Schichten, Schluessel, Zeit, Bedienbarkeit, Mocks, verlorene Leerzeichen, Aussehen |
| [`checks/arguments-per-line.js`](templates/checks/arguments-per-line.js) mit [Test](templates/checks/arguments-per-line.test.js) | eigene Regel fuer den Umbruch |
| [`checks/styles.ts`](templates/checks/styles.ts) mit [Test](templates/checks/styles.test.ts) | Farben, Hell und Dunkel, Kontrast, `@media` in CSS und `<style>` |
| [`checks/catalog/pictures.test.ts`](templates/checks/catalog/pictures.test.ts) mit [`playwright.config.ts`](templates/checks/catalog/playwright.config.ts) | axe und Ueberlauf an jedem Bild des gebauten Katalogs |
| [`src/styles/tokens.css`](templates/src/styles/tokens.css) | Tokens, die der Test liest |
| [`src/wire/read.ts`](templates/src/wire/read.ts) mit [Test](templates/src/wire/read.test.ts) | tolerantes Lesen |
| [`src/wire/version.ts`](templates/src/wire/version.ts) mit [Test](templates/src/wire/version.test.ts) | Kopf einer Zeile (`Versioned`), Vergleich der Versionen |
| [`src/wire/call.ts`](templates/src/wire/call.ts) | Aufruf des Servers mit Zeitlimit |
| [`src/wire/app-version.ts`](templates/src/wire/app-version.ts) mit [Test](templates/src/wire/app-version.test.ts) | Version des Backends aus jeder Antwort, Vergleich mit der Seite |
| [`src/wire/new-id.ts`](templates/src/wire/new-id.ts) mit [Test](templates/src/wire/new-id.test.ts) | UUIDv7 im Worker und im Browser |
| [`src/shared/search/found-by.ts`](templates/src/shared/search/found-by.ts) mit [Test](templates/src/shared/search/found-by.test.ts) | Suche ohne Akzente, sobald es eine Auswahl gibt |
| [`src/shared/money-field/model.ts`](templates/src/shared/money-field/model.ts) mit [Test](templates/src/shared/money-field/model.test.ts) | getippter Betrag in der kleinsten Einheit, sobald es ein Geldfeld gibt |
| [`src/shared/iban-field/model.ts`](templates/src/shared/iban-field/model.ts) mit [Test](templates/src/shared/iban-field/model.test.ts) | IBAN pruefen und gruppieren, sobald es eine gibt |
| [`src/shared/phone-field/phone-number.ts`](templates/src/shared/phone-field/phone-number.ts) mit [Test](templates/src/shared/phone-field/phone-number.test.ts) | Telefonnummer lesen und zeigen, sobald es ein Feld dafuer gibt, braucht `libphonenumber-js` |
| [`src/wire/test-server.ts`](templates/src/wire/test-server.ts) | HTTP-Server fuer Tests durch den Container |
| [`checks/package.test.ts`](templates/checks/package.test.ts) | Versionen exakt, keine Bibliothek fuer Mocks oder globalen Zustand, jede Art von Test hat einen Befehl und steht im Pruefbefehl |
| [`vitest.config.ts`](templates/vitest.config.ts), [`test-env.d.ts`](templates/src/worker/test-env.d.ts) | Tests im Worker mit D1, braucht `migrations/` |
| [`wrangler.jsonc`](templates/wrangler.jsonc) | Einstieg und D1 des Workers |

Ohne Oberflaeche entfallen `checks/styles.ts`, sein Test, `checks/catalog/`, `src/styles/` und `test-server.ts`. Mit
Oberflaeche ist der Test der Stylesheets rot, bis es neben den Tokens ein zweites gibt. Ohne Telefonfeld entfaellt
`src/shared/phone-field/`, sonst fehlt dem Compiler das Paket.

Ohne Worker entfallen `tsconfig.worker.json`, `wrangler.jsonc`, `vitest.config.ts`, `src/worker/`, die Pakete
`vitest`, `wrangler` und `@cloudflare/vitest-plugin` sowie ihre Befehle in `package.json`. Mit Bausteintests bleibt
`vitest`, und der Befehl `test:component` kommt dazu, auch in `check`, siehe [checks](references/checks.md).
In `eslint.config.js` muss dann nur `'./tsconfig.worker.json'` aus `project` weg. Alles andere zum Worker greift ohne
diese Dateien ins Leere. Loeschen darfst du `ROUTE`, `OTHER_AREA`, `NO_WORKER`, `SQL`, `.wrangler/` und die
Bloecke fuer `src/worker/`.

Alle Beispiele stammen aus dem erfundenen Projekt `acme/shop`.
