---
name: swift
version: 1
description: 'Was in Swift und SwiftUI anders geht als in `software-engineering`, fuer iPhone, iPad und Mac: Module, beobachtbares Modell statt Query-Cache, Formular, Codable, Katalog-App, Tests unter Linux und auf dem Mac, Fallen. Vor jeder Arbeit an Swift-Code laden, zusammen mit `software-engineering`. Triggers auf Swift, SwiftUI, Package.swift, iOS, Xcode, XcodeGen, Simulator, @Observable, @MainActor, Swift Testing, XCUITest, SwiftLint, TestFlight.'
---

# swift

> Alle Bloecke und Vorlagen sind mit Xcode 27.0 auf einem Mac uebersetzt und getestet. Die
> Gegenproben schlugen an, die zu den Importen nur mit dem Schalter aus „Module“. Nicht geprueft sind der Bau unter
> Linux, VoiceOver, gewoehnliche Knoepfe mit eingeschalteter Tastatursteuerung, Diktat, Tests durch die App auf dem Mac
> und ein wirklich getrenntes Netz. Seitdem kamen die Sperre nach `canCancel`, Regel 11 in
> [components](references/components.md) und die Regeln 14 und 15 in [data](references/data.md) dazu. Anzeige-Typ,
> Beispiele und `AddressForm` dafuer sind unter Linux getestet, Views und Modelle auf keinem Mac gebaut. Ebenso wenig
> gebaut sind die Regeln 12 und 13 in [components](references/components.md), „Bedienbarkeit“ in
> [checks](references/checks.md) und die Breite 320 im Katalog.

Zusatz zum Skill `software-engineering`. Lies zuerst dort die Regeln zur Aufgabe, dann hier, was Swift anders macht.
Ohne `software-engineering` ist dieser Skill unvollstaendig.

## Werkzeuge

| Aufgabe | Festgelegt | Nicht |
|---|---|---|
| Sprache | Swift 6.4, Sprachmodus 6, Warnungen rot | Sprachmodus 5 |
| Oberflaeche | SwiftUI, eine Codebasis fuer iPhone, iPad und Mac | UIKit oder AppKit, ausser wo SwiftUI etwas nicht kann |
| Zustand | `@Observable` | `ObservableObject`, Combine, eine Architektur-Bibliothek |
| Netz | `URLSession` hinter einem eigenen Protokoll | Alamofire und Aehnliches |
| Aussehen | `swift format`, liegt der Toolchain bei | ein zweiter Formatter |
| Linter | SwiftLint, nur die Regeln aus der Vorlage, mit `--strict`. Den Umbruch stellt `break-arguments.pl` her. | die Vorgaben von SwiftLint, sie streiten mit `swift format` |
| Tests | Swift Testing (`@Test`, `#expect`) | XCTest, ausser fuer Tests durch die App |
| Xcode-Projekt | XcodeGen aus `project.yml` | eine eingecheckte `.xcodeproj` |
| Katalog | eigene App, Ziel `Catalog` | Storybook-Nachbauten von Dritten |

- Mindestens iOS 26 und macOS 26, gebaut mit Xcode 27.
- Fremde Pakete gibt es keine, solange die Plattform reicht. Das erste braucht eine Decision.
- Was SwiftUI nicht braucht, baut und testet unter Linux im Devcontainer (`swift:6.4.4-noble`). Alles andere nur auf
  einem Mac, siehe [checks](references/checks.md).

## Module

```
App (Container, Adapter) ──► ShopModel ──► ShopContent ──► ShopContract
        └──────────────────► ShopUI ─────► ShopContent
Catalog ───────────────────► ShopUI
```

| Modul | Inhalt | Baut unter Linux |
|---|---|---|
| `ShopContract` | API-Typen mit `Codable`, Kennungen, tolerantes Lesen | ja |
| `ShopContent` | Anzeige-Typen, Aktionen, Uebersetzung, Beispieldaten, Formulare als Werte | ja |
| `ShopModel` | ein Modell je Bereich, Zugriff auf die Routen, Protokolle fuer die Aussenwelt | ja |
| `ShopUI` | Seiten, Bausteine, Tokens | nein |
| App-Ziel `Shop` | `@main`, Container, Adapter fuer Netz und Keychain | nein |

Damit prueft der Compiler, was im Web der Linter prueft: Eine View kann das Modell nicht importieren. SwiftPM meldet
einen fehlenden Eintrag im Paket nur mit `--explicit-target-dependency-import-check error`.

## Abweichungen von `software-engineering`

| `software-engineering` | In Swift |
|---|---|
| Query-Cache | Ein `@Observable`-Modell je Bereich, siehe [data](references/data.md). Das ist kein globaler Speicher: Es wird uebergeben, nie als `shared` oder ueber `.environment` geholt. |
| Zustand in der Adresse | Seite und Filter liegen im Modell des Bereichs |
| Entwurf liegt im Formular | Er liegt als reiner Wert im Modell. So laeuft sein Test unter Linux. |
| Ordner je Baustein | Gleicher Ordnername in `ShopContent` und `ShopUI`. Dateinamen sind im Modul eindeutig, also nie `types.swift`. |
| Union | `enum` mit Werten. Ein Fall mit Aktionen traegt ein eigenes `struct`, damit ein Teil genau ihn nehmen kann. |
| Aussehen haengt in CSS am Zustand | Ein `switch` ueber den Zustand waehlt Tokens, an einer Stelle je Teil |
| `@container` | `ViewThatFits`, sonst `onGeometryChange` am Baustein, nie die Breite des Fensters |
| Fehlergrenze je Bereich | Gibt es nicht: Ein Absturz beim Zeichnen beendet die App. Deshalb kein `!`, kein `try!`, kein Zugriff ueber einen ungeprueften Index in einer View. |
| Bausteintest im nachgebauten Browser | Test des Werts unter Linux, nur fuer Fokus und Scrollen ein Fenster auf dem Mac |
| Browsertest | XCUITest je Hauptweg gegen einen Stub-Server |
| Adresse je Bild | Startargumente der Katalog-App |

## Details

| Thema | Datei | Lesen bei |
|---|---|---|
| **Bausteine** | [`references/components.md`](references/components.md) | View, Anzeige-Typ, Aktion, Liste, Formularfeld, Rueckfrage, Knopf, Auswahl mit Suche |
| **Daten** | [`references/data.md`](references/data.md) | Modell, Container, Route, Codable, Nebenlaeufigkeit, Formular, 401, Neulesen |
| **Pruefung** | [`references/checks.md`](references/checks.md) | neuem Projekt, Formatter, Linter, Test, Katalog, Bilder |
| **Fallen** | [`references/pitfalls.md`](references/pitfalls.md) | jeder Aenderung an Swift-Code |

## Vorlagen

Unter [`templates/`](templates/), fuer ein neues Projekt an denselben Pfad. `Shop` wird durch den Namen des Projekts
ersetzt.

| Datei | Zweck | Stand |
|---|---|---|
| [`Kit/Package.swift`](templates/Kit/Package.swift) | vier Module, drei Testziele, Testhilfen, Warnungen rot | gebaut |
| [`project.yml`](templates/project.yml) | App, Katalog, Tests durch die App | erzeugt und gebaut |
| [`.swift-format`](templates/.swift-format), [`.swiftlint.yml`](templates/.swiftlint.yml) | Aussehen, Umbruch, Zeit, Farben | ausgefuehrt, jede Regel verletzt |
| [`Catalog/`](templates/Catalog/) | Katalog-App | gebaut fuer iOS und macOS |
| [`TolerantReading.swift`](templates/Kit/Sources/ShopContract/TolerantReading.swift) | Listen und Werte tolerant lesen | getestet |
| [`Recent.swift`](templates/Kit/Sources/ShopModel/Recent.swift), [`ReadLoop.swift`](templates/Kit/Sources/ShopModel/ReadLoop.swift) | begrenzter Cache, Schleife zum Neulesen | uebersetzt und benutzt |
| [`Bounded.swift`](templates/Kit/Tests/ShopTestSupport/Bounded.swift) | Warten im Test mit Obergrenze | uebersetzt und benutzt |
| [`TransportDouble.swift`](templates/Kit/Tests/ShopModelTests/TransportDouble.swift) | Ersatz fuer das Backend, antwortet nur mit Beispielen des Vertrags | uebersetzt und benutzt |
| [`ClockDouble.swift`](templates/Kit/Tests/ShopModelTests/ClockDouble.swift) | Zeit im Test, vergeht nur beim Warten | uebersetzt und benutzt |
| [`WindowTests.swift`](templates/Kit/Tests/ShopUITests/WindowTests.swift) | Klick, Eingabe und Fokus in einem Fenster des Mac | uebersetzt und benutzt |
| [`break-arguments.pl`](templates/scripts/break-arguments.pl) | Umbruch ab drei Argumenten herstellen | ausgefuehrt |
| [`catalog-shots.sh`](templates/scripts/catalog-shots.sh) | ein Bild je Zustand, hell und dunkel | ausgefuehrt |

Alle Beispiele stammen aus dem erfundenen Projekt `acme/shop`.
