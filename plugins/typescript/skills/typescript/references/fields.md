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

Bibliotheken fuer Telefonnummern und Bilder der Flaggen legt dieser Skill nicht fest. Nenn dem User Kandidaten, siehe
`libraries` 2.
