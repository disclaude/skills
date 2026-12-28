# Oberflaeche: Felder und Darstellung nach Fach

Gilt fuer jedes Feld, jede Auswahl, jede Tabelle und jeden Wert auf dem Bildschirm. Wie ein Formular speichert, steht in
[ui-forms](ui-forms.md).

## Grundregel

**1. Richte Feld und Darstellung nach dem, was der Wert fachlich ist, nicht nach seinem Datentyp.**
Beispiel: Telefonnummer, Land und IBAN sind im Code alle Text. Auf dem Bildschirm sind es drei verschiedene Felder.
Steht ein Wert nicht in den Regeln 8 bis 17, sagt die Beschreibung des Use Case, wie er aussieht und wonach man ihn
sucht, siehe Regel 1 in [use-cases](use-cases.md).
Beispiel: Eine Filiale steht als „Koeln Mitte (K02)“ da, gesucht wird nach Ort und Kuerzel.
Pruefung: Review. Ein blosses Textfeld fuer einen Wert aus dieser Datei ist ein Befund.

**2. Bau ein fachliches Feld einmal, als eigene Art zwischen Grundbaustein und Baustein.**

| | Grundbaustein | Fachliches Feld | Baustein eines Fachgebiets |
|---|---|---|---|
| Kennt | nur die Bedienung | die Bedeutung eines Werts, kein Fachgebiet | ein Fachgebiet |
| Beispiel | `Button`, Dropdown | `CountryField`, `PhoneField`, `MoneyField` | Auswahl des Lieferstatus |
| Liegt | von Anfang an in `shared/` | von Anfang an in `shared/` | im Fachgebiet, Regel 8 in [ui-building](ui-building.md) |
| Bekommt | einfache Props | `label`, Wert, Meldungen, `isLocked`, `onChange` | `content` und `onAction` |
| Dateien | ohne `model.ts` | mit `model.ts`: lesen, schreiben, suchen | alle |
| Feste Woerter | von aussen | stehen in ihm, etwa „Keine Treffer“ | stehen in ihm |

Es entsteht, wenn die erste Seite es braucht, dann mit dem Umfang aus den Regeln unten, nie auf Vorrat. Was es vom
Server braucht, bekommt es gereicht, es laedt nicht selbst.
Beispiel: `acme/shop` liefert nur in ein Land. Es gibt kein `CountryField`.
Bilder im Katalog: leer, gefuellt, Fehler, gesperrt, bei einer Auswahl auch offen und ohne Treffer.
Pruefung: Review. Zwei Felder fuer dieselbe Bedeutung sind ein Befund.

**3. Speicher jeden Wert in einer einheitlichen Form und mach ihn nur in der Anzeige schoen.**

| Wert | Gespeichert | Angezeigt |
|---|---|---|
| Land | `DE` (ISO 3166-1) | Flagge und „Deutschland“ |
| Telefon | `+491713920012` (E.164) | `+49 171 3920012` |
| Geld | `1999` und `EUR`, siehe Regel 6 in [ground-rules](ground-rules.md) | 19,99 € |
| IBAN | ohne Leerzeichen | `DE89 3704 0044 0532 0130 00` |
| Tag | `2027-05-03`, ohne Uhrzeit und Zeitzone | Mo., 3. Mai 2027 |

Das Feld versteht beim Eingeben und Einfuegen jede uebliche Schreibweise. Das Backend prueft und vereinheitlicht noch
einmal, siehe Regel 11 in [interface](interface.md).
Pruefung: `model.test.ts` schreibt jeden Wert und liest ihn wieder ein, es kommt derselbe heraus.

## Auswahl

**4. Waehl den Baustein nach der Zahl der Werte.**

| Werte | Baustein |
|---|---|
| bis 5 | alle sofort sichtbar, etwa als Optionsfelder, kein Dropdown |
| ab 6 | Dropdown mit Suche, Regel 5 |
| mehr, als eine Seite der Schnittstelle liefert | Suche auf dem Server, Regel 6 |

Beispiel: Drei Versandarten stehen nebeneinander. 27 Laender stehen im Dropdown.
Pruefung: Review.

**5. Gib jedem Dropdown diesen Mindestumfang.** Nimm dafuer die Bibliothek, die der Skill des Frameworks nennt.

- Tippen sucht sofort, ohne auf Gross und Klein oder Akzente zu achten.
- Pfeiltasten waehlen, Enter uebernimmt, Escape schliesst und aendert nichts.
- Ohne Fund steht „Keine Treffer“ da und wird vorgelesen, siehe Regel 21 in [ui-look](ui-look.md).
- Ein freiwilliges Feld laesst sich wieder leeren.
- Jede Zeile zeigt den Wert so wie die Regeln 8 bis 17, nicht nur seinen Namen.

Beispiel: „osterreich“ findet „Österreich“, „strasse“ findet „Hafenstraße“.
Pruefung: Ein Test der Suche mit Akzent und `ß`. Einmal im Browser nur mit der Tastatur waehlen, leeren und abbrechen.

**6. Such auf dem Server, wenn die Werte nicht auf eine Seite passen, und lad beim Scrollen nach.** Gesucht wird nach
einer kurzen Pause im Tippen. Eine spaete Antwort ersetzt keine neuere, siehe Regel 13 in [ui-data](ui-data.md). Zur
Obergrenze siehe Regel 9 in [database](database.md).
Der gewaehlte Wert behaelt seinen Namen, auch wenn er nicht unter den Treffern ist.
Beispiel: Gewaehlt ist „Kim Beispiel“, du suchst „Muster“. Im Feld steht weiter der Name, nicht die Kennung.
Bilder: sucht, Treffer, keine Treffer, Fehler mit „Erneut versuchen“.
Pruefung: Ein Bausteintest gibt Treffer ohne den gewaehlten Wert hinein und findet seinen Namen im Feld.

**7. Zeig bei einer Mehrfachauswahl alles Gewaehlte und lass jedes einzeln entfernen.**
Beispiel: „Rot“ und „Blau“ stehen im Feld, jedes mit einem Knopf „Rot entfernen“. Die Liste bleibt beim Waehlen offen.
Pruefung: Bild im Katalog mit so vielen Werten, dass sie umbrechen.

## Felder

**8. Land: Zeig die Flagge vor dem Namen, haeufige Laender oben, und such nach Name und Kuerzel.**
Beispiel: Oben stehen Deutschland, Oesterreich und die Schweiz. „at“ findet Oesterreich.
Die Flagge ist ein Bild, kein Emoji: Chrome und Edge zeichnen unter Windows nur die zwei Buchstaben. Sie liegt im
Projekt, nicht bei einem fremden Dienst. Sie ist Schmuck und bleibt beim Vorlesen stumm, der Name wird vorgelesen.
Fuer eine Sprache steht nie eine Flagge, sondern ihr Name: „Deutsch“ spricht man in mehreren Laendern.
Pruefung: Review des Bilds unter Windows. Ein Test der Suche nach dem Kuerzel.

**9. Telefon: Trenn Vorwahl und Nummer, erkenn Eingefuegtes und mach die Anzeige antippbar.** Die Vorwahl waehlst du
ueber das Land mit Flagge, denn `+1` gilt in mehreren Laendern.
Beispiel: Du fuegst „0049 171 3920012“ ein. Das Land springt auf Deutschland, in der Nummer steht „171 3920012“.
Angezeigt ist es ein Link auf `tel:+491713920012`.
Laengen und Gruppen je Land kommen aus einer gepflegten Bibliothek, nicht aus einem eigenen Muster. Sie veraltet
trotzdem: Haelt das Feld eine Nummer fuer unbekannt, warnt es nur.
Pruefung: Tests mit `+49`, `0049`, `0171` und einer Nummer aus einem anderen Land. Nimm Nummern, die fuer Film und Buch
reserviert sind, in Deutschland etwa `0171 3920000` bis `0171 3920099`. Eine ausgedachte kann jemandem gehoeren.

**10. Geld: Schreib Betraege rechtsbuendig und die Waehrung ans Feld. Lies Komma und Punkt eindeutig oder frag nach.**

| Eingabe in EUR | Ergibt |
|---|---|
| `1234,5` und `1.234,50` | 1.234,50 € |
| `12.50` | 12,50 €, der Punkt vom Ziffernblock meint ein Komma |
| `1.234` | 1.234,00 € |
| `1,234` | Meldung am Feld: eine Stelle zu viel oder englisch fuer 1234 |

Beim Verlassen zeigt das Feld den verstandenen Betrag. Pruef das Zahlenfeld einer Bibliothek mit `12.50`, bevor du es
fuer Geld nimmst: Manche machen daraus 1250.
Pruefung: Ein Test mit den Zeilen dieser Tabelle, dazu JPY ohne Nachkommastellen.

**11. IBAN: Zeig Vierergruppen, nimm jede Schreibweise mit Leerzeichen und pruef die Pruefziffer beim Verlassen des
Felds.**
Beispiel: Zwei vertauschte Ziffern ergeben sofort „Diese IBAN stimmt nicht“, nicht erst eine geplatzte Lastschrift.
Pruefung: Ein Test mit einer richtigen und einer vertauschten IBAN.

**12. Datum: Lass es eintippen und im Kalender waehlen, und zeig den Wochentag dazu.** Ein Tag ohne Uhrzeit ist kein
Zeitpunkt und wechselt nicht mit der Zeitzone.
Beispiel: Du tippst „3.5.2027“, daneben steht „Montag“.
Pruefung: Ein Test liest `2027-05-03` in einer Zone westlich von Greenwich, es bleibt der 3. Mai.

**13. Person: Zeig den Namen mit Bild oder Initialen und such nach Name und Mailadresse.** In der Auswahl steht die
Mailadresse darunter, sie trennt Gleichnamige. Bild und Initialen sind Schmuck und bleiben beim Vorlesen stumm.
Beispiel: „KB Kim Beispiel“, darunter `kim@shop.example`.
Pruefung: Bild im Katalog mit zwei Gleichnamigen und einer Person ohne Bild.

**14. Adresse: Halt die Reihenfolge des Landes ein und hilf beim Ausfuellen.** Das Land steht oben, denn es bestimmt die
uebrigen Felder.
Fragst du nach Angaben des Nutzers selbst, traegt jedes Feld seinen `autocomplete`-Wert, auch ausserhalb der Adresse:

| Feld | `autocomplete` |
|---|---|
| Name, Mailadresse | `name`, `email` |
| Strasse mit Hausnummer | `address-line1` |
| Postleitzahl, Ort | `postal-code`, `address-level2` |
| Land als Kuerzel | `country` |
| Telefon: ganz, nur Vorwahl, nur Nummer | `tel`, `tel-country-code`, `tel-national` |

Fuer die IBAN gibt es keinen Wert. In einem Feld fuer fremde Angaben steht `off`, etwa wenn ein Mitarbeiter einen Kunden
erfasst.
Den Ort schlaegt das Feld zur Postleitzahl vor, der Nutzer darf ihn aendern. Ein fremder Dienst dafuer braucht einen
Steckbrief, siehe Regel 1 in [external-services](external-services.md).
Beispiel: In Deutschland steht „50667 Koeln“, in den USA steht der Ort vor der Postleitzahl.
Pruefung: Review. Der Browser fuellt das Formular mit einem Klick richtig aus.

**15. Status: Zeig Wort, Farbe und Symbol und biete nur an, was gerade erlaubt ist.** Was erlaubt ist, sagt das Backend,
siehe Regel 8 in [ui-components](ui-components.md). Eine Auswahl laesst weg, was nicht erlaubt ist, ein Knopf bleibt
gesperrt stehen.
Beispiel: „Versandt“ steht gruen mit einem Lastwagen da. Eine versandte Bestellung bietet „Offen“ nicht mehr an.
Loest ein Wechsel einen Vorgang aus, ist er ein Knopf und keine Auswahl, siehe Regel 3 in [use-cases](use-cases.md).
Beispiel: „Stornieren“.
Pruefung: Bild je Status. Ohne Farbe bleibt jeder erkennbar.

## Tabelle und Datei

**16. Gib jeder Tabelle Sortieren und Blaettern und mach sie auf dem Handy lesbar.**

- Der Kopf einer sortierbaren Spalte ist ein Knopf. Die sortierte Spalte traegt Pfeil und `aria-sort`.
- Gibt es mehr als eine Seite, sortiert der Server, sonst ordnest du nur die eine. Sortierung und Seite stehen in der
  Adresse, siehe Regel 2 in [ui-data](ui-data.md).
- Zahlen stehen rechtsbuendig, mit gleich vielen Nachkommastellen und gleich breiten Ziffern.
- Wird es eng, steht jede Zeile als Block da, mit dem Namen der Spalte vor dem Wert. Die Breite misst die Tabelle
  selbst, siehe Regel 6 in [ui-building](ui-building.md). Nur wo der Vergleich der Spalten zaehlt, scrollt
  sie in ihrem Kasten.

Beispiel: Auf dem Handy steht „Bestellung 4711“, darunter „Kunde: Kim Beispiel“ und „Betrag: 19,99 €“.
Pruefung: Bild bei 320 Pixeln. Ein Test der Schnittstelle sortiert ueber mehr als eine Seite.

**17. Datei: Lass sie ablegen und auswaehlen und sag vorher, was erlaubt ist.**

- Neben der Ablage steht immer ein Knopf, die Tastatur kann nichts ziehen.
- Erlaubte Typen und Groesse stehen am Feld, bevor jemand waehlt.
- Zu Grosses und Falsches lehnt das Feld sofort ab, mit Grund an der Datei. Die Pruefung am Inhalt macht der Server,
  siehe Regel 13 in [security](security.md).
- Beim Hochladen steht der Fortschritt da, bei einem Bild die Vorschau. Jede Datei laesst sich einzeln entfernen und
  nach einem Fehler noch einmal schicken.

Beispiel: „PNG oder JPEG, hoechstens 10 MB“. Von drei Fotos ist eins zu gross. Zwei laden, am dritten steht der Grund.
Pruefung: Bilder „leer“, „laedt“, „abgelehnt“ und „fertig“ im Katalog.
