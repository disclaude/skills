# Fallen

> Ein Teil der Fallen ist mit Xcode 27.0 auf einem Mac gemessen. Die uebrigen stammen aus einer gebauten App
> oder aus der Dokumentation von Apple und sind nicht nachgestellt.

## Aktualisiert sich nicht

- `state?.reviewAnswered(try await write())` meldet die Aenderung, bevor die Antwort da ist. Die Seite zeichnet nicht
  neu. Erst `let review = try await write()`, dann zuweisen.
- SwiftUI merkt sich nur, was `body` gelesen hat. Was hinter `@ObservationIgnored` liegt, loest nie etwas aus.
- `self.x = …` im `init` geht bei einem `@State` mit Anfangswert oder einem `Optional` verloren: siehe Regel 4
  in [components](components.md).

- `.disabled(true)` nimmt einem Textfeld den Fokus und gibt ihn danach nicht zurueck. Nach dem Senden ist die Tastatur
  zu, siehe Regel 6 in [components](components.md). Fuer Knoepfe mit eingeschalteter
  Tastatursteuerung ist das nicht gemessen.
- Ein `set`, das nichts uebernimmt, setzt das Textfeld nicht zurueck: Es zeigt weiter das Getippte.

## Zeigt das Falsche

- Nach jedem `await` kann das Modell schon woanders stehen, siehe Regel 2 in [data](data.md).
- Schriften, die nicht registriert sind, ersetzt `Font.custom` still durch die Systemschrift. Das trifft auch
  `#Preview` und Katalog.
- `LazyVStack` schaetzt die Hoehe ungezeichneter Zeilen. Wer beim Nachladen den Scrollstand halten muss, nimmt `VStack`.

## Lebt zu lange oder endet nie

- `Task { [weak self] in await self?.follow() }` haelt `self` waehrend der ganzen Schleife. Greif je Durchlauf neu zu,
  wie `readRepeatedly` in [`ReadLoop.swift`](../templates/Kit/Sources/ShopModel/ReadLoop.swift).
- `Task.detached` uebernimmt den Abbruch von `.task(id:)` nicht und rechnet zu Ende.
- `URLSession` mit Delegate haelt ihn, bis `invalidateAndCancel()` laeuft.
- `withCheckedContinuation` beachtet keinen Abbruch. Ein Test, der darauf wartet, hing in der CI rund vier Stunden. Nimm
  `bounded`.

- Der erste rote Test durch die App haelt `xcodebuild` bis zu zehn Minuten an, siehe [checks](checks.md).

## Netz und JSON

- `URLSession` wartet ohne Angabe 60 Sekunden auf eine Antwort, eine troepfelnde liest sie sieben Tage lang. Siehe
  Regel 11 in [data](data.md).
- `URLComponents` laesst `+` im Wert einer Abfrage stehen, der Server liest ein Leerzeichen. Ersetz es durch `%2B`.
- Bau Pfade aus einzelnen Segmenten und escape jedes fuer sich, auch `/`. Weis `.` und `..` ab.
- `Codable` laesst `nil` beim Schreiben weg, statt `null` zu schreiben. Loescht `null` im Vertrag einen Wert, schreib
  `encode(to:)` selbst mit `encodeNil(forKey:)`.
- `JSONDecoder` verliert die Reihenfolge der Schluessel eines Objekts.

## Paket und Projekt

- Zwei Dateien mit demselben Namen in einem Modul lehnt der Compiler ab, auch in verschiedenen Ordnern.
- XcodeGen setzt an jedem Ziel eine eigene `CODE_SIGN_IDENTITY`. Eine Angabe unter `settings` des Projekts wirkt nicht,
  der Bau fuer den Mac verlangt dann ein Entwicklerteam.
- Ein `#require` in einem `#require` uebersetzt nicht.

## Mac

- Das erste Textfeld oder der erste Knopf eines neuen Fensters bekommt den Fokus. Steht dort „Loeschen“, liegt er
  darauf.
- Ein Klick gibt einem `Button` auf dem Mac keinen Fokus. Soll Escape ihn erreichen, setz den Fokus selbst.
- `scenePhase` sagt nicht, ob eine andere App vorn ist. Dafuer gibt es `NSApplication.didBecomeActiveNotification`.

## Linux

- Zwei Typen mit rund 25 Feldern stuerzten unter Swift 6.4.0 beim Freigeben oder bei der Rueckgabe aus `async` ab. Es
  half, ein Feld als `final class` zu kapseln oder ans Ende zu stellen. Die Ursache ist unbekannt. Pruef bei einem
  Absturz ohne Meldung zuerst die Groesse des Typs.
- `os.Logger` gibt es dort nicht. Schreib hinter `#if !canImport(os)` einen leeren Ersatz mit denselben Aufrufen, dann
  bauen die Module auch dort.
