# Fallen

## Typen, die mehr versprechen, als sie halten

- Ein JSON-Import weitet `"kind": "open"` zu `string`. `satisfies` hilft dort nicht. Lies die Datei mit dem Schema oder
  schreib die Daten in eine `.ts`-Datei mit `satisfies`.
- `const state = { kind: 'open' }` weitet `kind` auch. `as const` oder ein angegebener Typ haelt es.
- Ein Objekt mit zusaetzlichen Feldern passt auf den kleineren Typ. Nur ein Literal prueft der Compiler auf fremde
  Felder.
- `JSON.parse` und `answer.json()` sind ungeprueft, bis ein Schema sie liest.

## Promises

Alle drei meldet `strictTypeChecked`, `recommended` keine davon.

- Ein Aufruf ohne `await` verschluckt seinen Fehler (`no-floating-promises`).
- `return load()` in einem `try` geht am `catch` vorbei, erst `return await load()` faengt den Fehler (`return-await`).
- `forEach` wartet nicht auf eine `async`-Funktion (`no-misused-promises`). Nimm `for … of` oder `Promise.all`.

## Zod

- `.catch('unknown')` verdeckt auch ein fehlendes Feld und einen falschen Typ. Nimm `openEnum`.
- `z.uuid()` lehnt `00000000-0000-0000-0000-000000000001` ab, weil die Version fehlt. Nimm in Tests `newId(…)`.
- `z.iso.datetime()` lehnt `+02:00` ab, erst `{ offset: true }` nimmt es.
- `.readonly()` friert nur die oberste Ebene ein und kennt kein `.pick` und `.extend`. Haeng es zuletzt an.
- `.optional()` ergibt `string | undefined` und passt mit `exactOptionalPropertyTypes` nicht auf `reason?: string`. Dort
  passt `.exactOptional()`.
- Die Meldung eines Fehlers zitiert Teile der Eingabe. Logg nur Pfad und Code.
- Nenn ein Schema nicht `Error`. Es verdeckt die Klasse, `new Error(…)` uebersetzt in der Datei nicht mehr.

## Worker

- Eine Variable auf oberster Ebene teilen sich alle Anfragen einer Instanz. Halt dort nur Konstanten, auch keine
  `Map` als Zwischenspeicher. `let` meldet der Linter, die `Map` nicht.
- Die Signatur eines fremden Dienstes (`external-services` 12) gilt fuer die Bytes aus `await request.arrayBuffer()`.
  Pruef sie mit `crypto.subtle.verify`, bevor du JSON daraus liest. `JSON.stringify` schreibt andere Leerzeichen.
- Version und Commit (`operations` 5) gibt der Deploy mit:
  `wrangler deploy --var APP_VERSION:1.8.0 APP_COMMIT:$(git rev-parse --short HEAD)`. Ein Worker hat keinen Start, sie
  stehen deshalb in der Zeile je Anfrage.
- `worker-configuration.d.ts` entsteht aus `wrangler.jsonc`. `wrangler types --check` meldet eine veraltete Datei.

## Werkzeuge

- `typescript-eslint` 8 bricht mit TypeScript 7 beim Start ab. Heb beide nur zusammen.
- Ein JSON-Import braucht in `node --test` `with { type: 'json' }`. Der Compiler verlangt es nicht.
- `test(…)` aus `node:test` gibt ein Promise zurueck. Die Ausnahme dafuer steht in `eslint.config.js`.
