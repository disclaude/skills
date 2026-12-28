# Felder

Was ein Feld koennen muss, steht in `ui-fields`. Hier steht, was davon in TypeScript fertig ist und wo Plattform oder
Bibliothek etwas anderes tun, als du erwartest.

**1. Such mit [`isFoundBy`](../templates/src/shared/search/found-by.ts), nicht mit `includes`.** Es ignoriert Gross und
Klein, Akzente und `ß`. Weitere Texte sind weitere Suchbegriffe, etwa das Kuerzel.

```ts
isFoundBy(query, country.name, country.code)
```

Die eingebaute Suche einer Bibliothek reicht auf Deutsch nicht: Base UI findet mit „osterreich“ kein „Österreich“,
UI SDK mit „strassen“ kein „Straßenland“.
Pruefung: Der Test daneben.

**2. Lies Geld mit [`readAmount`](../templates/src/shared/money-field/model.ts) aus einem Textfeld mit
`inputMode="decimal"`.** Es gibt die kleinste Einheit zurueck oder `undefined`, dann steht eine Meldung am Feld. Die
Nachkommastellen kommen aus `DECIMALS`, siehe [types](types.md).
Nimm weder `Number(…)` noch das Zahlenfeld aus Base UI oder UI SDK: Mit `de-DE` machen beide aus „12.50“ den Wert 1250.
Pruefung: Der Test daneben mit den Zeilen aus `ui-fields` 10.

**3. Lies und zeig eine IBAN mit [`model.ts`](../templates/src/shared/iban-field/model.ts).** Eine Bibliothek braucht es
nicht. Ob es das Konto gibt, sagt die Pruefziffer nicht.
Pruefung: Der Test daneben.

**4. Hol den Namen eines Landes aus `Intl.DisplayNames`, die Liste der Laender vom Backend.** `Intl` kennt zu jedem
Kuerzel den Namen, zaehlt die Kuerzel aber nicht auf.

```ts
const names = new Intl.DisplayNames(['de'], { type: 'region' });
```

Beispiel: `names.of('AT')` ergibt „Österreich“.
Pruefung: Review. Eine Liste mit Namen im Code ist ein Befund.

**5. Halt einen Tag als Text `2027-05-03` und formatier ihn in `time.ts` mit `timeZone: 'UTC'`.**
`new Date('2027-05-03')` ist Mitternacht in UTC. Formatierst du ihn in einer Zone westlich davon,
steht der Vortag da.
Pruefung: Ein Test von `time.ts` mit `TZ=America/New_York`.

**6. Schick Dateien mit `XMLHttpRequest`, wenn der Fortschritt zu sehen sein soll.** Sein `upload` meldet ihn. `fetch`
und damit `call` melden ihn nicht. Der Aufruf steht in `wire/`, die Antwort liest du genauso.
Das Zeitlimit zaehlt nur die Zeit ohne Fortschritt (`ui-data` 14): Jedes `progress` an `upload` startet die acht
Sekunden neu, danach bricht `abort()` ab. `timeout` an der Anfrage zaehlt die ganze Dauer, setz es nicht.
Pruefung: Review.

**7. Lies eine Telefonnummer mit `libphonenumber-js`, nur in einer eigenen Datei neben dem Feld.** `model.ts` kennt kein
Paket, und das Objekt der Bibliothek verlaesst die Datei nicht.

```ts
// shared/phone-field/phone-number.ts
import parsePhoneNumber from 'libphonenumber-js';
import type { CountryCode } from 'libphonenumber-js';

export type PhoneNumber = {
    /** E.164, such as +491711234567. */
    readonly stored: string;
    readonly shown: string;
    readonly country: CountryCode | undefined;
    /** False only warns: the numbering plans in the package grow old. */
    readonly isPossible: boolean;
};

/** The chosen country counts only for a number that names none itself. */
export const readPhoneNumber = (text: string, chosen: CountryCode): PhoneNumber | undefined => {
    const number = parsePhoneNumber(text.trim().replace(/^00/, '+'), chosen);
    return number === undefined
        ? undefined
        : {
            stored: number.number,
            shown: number.formatInternational(),
            country: number.country,
            isPossible: number.isPossible(),
        };
};
```

- `libphonenumber-js` ohne Zusatz genuegt, im Bundle 119 KB, mit gzip 29 KB. `isPossible` prueft nur die Laenge, und das
  grosszuegig: `+49 171 12` gilt als moeglich. Die Ziffern prueft erst `isValid()` aus `libphonenumber-js/max`, 192 KB,
  mit gzip 49 KB.
- `country` fehlt, wenn die Nummer das Land nicht verraet, etwa bei `+1 555 555 0123`. Dann bleibt das gewaehlte stehen.
- Die Vorwahl zum Land gibt `getCountryCallingCode('DE')`, ohne `+`. Aus dem Kuerzel vom Backend wird mit
  `isSupportedCountry(code)` ein `CountryCode`. Sieben unbewohnte oder winzige Gebiete wie `AQ` kennt
  das Paket nicht, das Feld laesst sie weg.
- E.164 kennt keine Durchwahl: Bei `0171 1234567 ext. 12` steht sie in `shown`, in `stored` fehlt sie. Wer sie braucht,
  gibt ihr ein eigenes Feld.

Pruefung: Ein Test daneben mit den Nummern aus `ui-fields` 9.

**8. Kopier die Flaggen aus `country-flag-icons` nach `public/flags/`.** Importieren laesst sich die einzelne SVG-Datei
nicht, das Paket gibt sie nicht frei. Die Komponenten fuer React brauchst du nicht.

```json
        "flags": "mkdir -p public/flags && cp node_modules/country-flag-icons/3x2/*.svg public/flags/",
```

Ruf es vor `build`, vor `catalog` und vor dem Entwicklungsserver auf. `public/flags/` gehoert in `.gitignore`. Die
Adresse ist das Kuerzel in Grossbuchstaben: `/flags/AT.svg`. Es sind 265 Dateien mit zusammen 178 KB, alle Laender aus
ISO 3166-1 sind dabei.
Gib dem Bild eine Groesse im Verhaeltnis 3 zu 2, etwa 24 mal 16 Pixel. Die Datei nennt keine, ohne CSS fuellt die Flagge
die Zeile.
Pruefung: Review des Bilds im Katalog. Einen Emoji statt der Flagge oder eine fremde Adresse findet es auch.
