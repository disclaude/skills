# Pruefung

> Jeder Swift-Block baut so mit Xcode 27.0 auf einem Mac. Unter Linux ist er nicht gebaut.

## Wo was laeuft

| Pruefung | Ort | Wann |
|---|---|---|
| `swift format lint --strict`, SwiftLint | Linux | jeder Pull Request |
| `swift build` und `swift test` fuer `ShopContract`, `ShopContent`, `ShopModel` | Linux | jeder Pull Request |
| App und Katalog bauen, fuer iOS und macOS | Mac | vor dem Merge, wenn sich `App/`, `Catalog/` oder `Kit/` geaendert hat |
| Tests mit Fenster (`ShopUITests`) | Mac | wie oben |
| Tests durch die App | Mac | wie oben |
| Bilder des Katalogs | Mac | bei sichtbarer Aenderung |
| Bedienbarkeit der Bilder, siehe unten | Mac | wie oben |

`ShopUI` steht ganz hinter `#if canImport(SwiftUI)`, sonst bricht `swift build` unter Linux.

`SWIFT_TREAT_WARNINGS_AS_ERRORS` in `project.yml` gilt nur fuer App und Katalog. Fuer das Paket steht
`.treatAllWarnings(as: .error)` in `Package.swift`.

Bau immer mit `--explicit-target-dependency-import-check error`. Ohne den Schalter uebersetzt `import ShopModel` in
`ShopUI`, sobald `ShopModel` einmal gebaut ist.

Gruen unter Linux heisst nicht, dass die App baut. Der Pull Request nennt das Ergebnis vom Mac und den Commit dazu.

## Aussehen

SwiftLint findet, wo ab drei Parametern oder Argumenten der Umbruch fehlt, kann ihn aber nicht herstellen.
[`break-arguments.pl`](../templates/scripts/break-arguments.pl) bricht an den gemeldeten Stellen um, `swift format`
ordnet den Rest. Es laesst vorhandene Umbrueche stehen (`respectsExistingLineBreaks`) und zieht deshalb nichts wieder
zusammen. Ein zweiter Durchgang aendert nichts.

```sh
perl scripts/break-arguments.pl
swift format --in-place --recursive App Catalog Kit AppTests
swift format lint --strict --recursive App Catalog Kit AppTests
swiftlint lint --strict
```

`multiline_call_arguments` mit der Grenze 2 gibt es seit SwiftLint 0.63.0. `multiline_arguments`, die aeltere Regel,
kennt keine Anzahl. Innerhalb der Interpolation eines Textes ist kein Umbruch erlaubt: Nimm dort eine Konstante.
Hat ein Repo alte Verstoesse, ist die Restliste eine Baseline:
`swiftlint lint --write-baseline .swiftlint-baseline.json`.

## Tests

| Ebene | Werkzeug | Beispiel |
|---|---|---|
| Reine Funktion | Swift Testing, Linux | `orderRow(order, now: now)` ergibt genau `OrderRowExample.cancelled.content` |
| Formular als Wert | Swift Testing, Linux | Neulesen mitten in der Eingabe |
| Modell | Swift Testing, Linux, Ersatz an `HttpTransport` | alte Antwort nach dem Blaettern |
| Baustein im Fenster | Swift Testing, `NSHostingView`, Mac | Fokus, Tastatur, Scrollstand |
| Ganze App | XCUITest gegen einen Stub-Server, Mac | anmelden und stornieren |

Der Ersatz an `HttpTransport`, [`TransportDouble.swift`](../templates/Kit/Tests/ShopModelTests/TransportDouble.swift),
nimmt den Namen eines Beispiels aus dem Vertrag, keinen eigenen Text. Eine Anfrage ohne vorbereitete Antwort macht den
Test rot. `after:` gibt eine Antwort erst nach einer anderen Anfrage, `version:` nur auf die passende Version.
Beispiel: `.given(cancel, "Refused.shipped", status: 409, after: cancel)` lehnt das zweite Stornieren ab.
Auch die Zeit hat einen Ersatz, [`ClockDouble.swift`](../templates/Kit/Tests/ShopModelTests/ClockDouble.swift): Sie
vergeht nur, solange das Modell wartet. „Stand von 14:05“ belegt dann die fuenf Minuten.

```swift
@MainActor @Test func aLateAnswerOfTheOldPageDoesNotReplaceTheNewOne() async throws {
    let transport = try TransportDouble()
        .givenHeld("GET /api/orders?page=1")
        .given("GET /api/orders?page=1", "OrderPage.first")
        .given("GET /api/orders?page=2", "OrderPage.second")
    let model = OrdersModel(
        orders: OrdersClient(transport: transport),
        sleep: { _ in throw CancellationError() },
        now: { testNow }
    )

    let first = Task { await model.read() }
    try await transport.untilAsked("GET /api/orders?page=1")
    model.act(.turn(2))
    try await until("page two") { model.content.titles == ["Bestellung 4721"] }
    transport.release("GET /api/orders?page=1")
    try await first.value(within: "the held answer")

    #expect(model.content.titles == ["Bestellung 4721"])
}
```

- `titles`, `example` und `TransportDouble` sind Helfer im Testziel. `example(name)` liest die Datei des Beispiels.
- `until` und `bounded` liegen in `ShopTestSupport`, auch fuer die Tests im Fenster.
- `read()` ist `internal`, der Test nimmt `@testable import`.
- Jedes Warten laeuft durch `bounded`, siehe [`Bounded.swift`](../templates/Kit/Tests/ShopTestSupport/Bounded.swift).
  Das Zeitlimit von Swift Testing bricht einen Test nur ab und wartet dann, bis er zurueckkehrt.
- Swift Testing laesst Tests parallel in einem Prozess laufen. Geteilter Zustand faellt so auf.
- Ein Test durch die App startet ohne gespeicherten Zustand: Einstellungen im Speicher, Benachrichtigungen aus, auf dem
  Mac `-ApplePersistenceIgnoreState YES`.
- Ruf `xcodebuild test` mit `-collect-test-diagnostics never` auf. Sonst sammelt es nach einem roten Test bis zu zehn
  Minuten lang Protokolle.
- Ein Test im Fenster braucht keine Berechtigung, siehe
  [`WindowTests.swift`](../templates/Kit/Tests/ShopUITests/WindowTests.swift). Das Fenster muss mit
  `orderFrontRegardless` geoeffnet sein, sonst kommt kein Klick an. Tippen geht auch ohne.
- Ein Test zum Fokus setzt ihn nach dem Oeffnen, bis er einige Durchlaeufe haelt: Anfangs nimmt SwiftUI ihn wieder weg.
- Tests im Fenster laufen nacheinander (`.serialized`), weil sie sich den Hauptthread teilen.
- Klick im Test nicht in ein Textfeld: AppKit wartet dort auf das Loslassen der Maus, und der Lauf haengt.
- Der Stub-Server liest die Beispiele des Vertrags und setzt nur Werte ein, etwa Nummer, Zeit und den getippten Text.
- Fuer Tests durch die App bekommen Bedienelemente ohne eindeutigen Namen ein `accessibilityIdentifier`.

## Katalog

Die Beispieldaten sind ein `enum` in `ShopContent`. Der Katalog zeigt `allCases`, ein Zustand kann dort also nicht
fehlen.

```swift
public enum OrderRowExample: String, CaseIterable, Sendable {
    case open, locked, sending, refused, cancelled, unknown

    // A new state of the row does not compile until it names its example.
    public init(_ state: OrderState) {
        switch state {
        case .open(let order):
            switch order.cancelling {
            case .idle: self = order.canCancel ? .open : .locked
            case .sending: self = .sending
            case .refused: self = .refused
            }
        case .cancelled: self = .cancelled
        case .unknown: self = .unknown
        }
    }

    public var content: OrderRowContent {
        switch self {
        case .open: open(.idle)
        case .locked: open(.idle, canCancel: false)
        case .sending: open(.sending)
        case .refused: open(.refused("Die Bestellung ist schon versandt."))
        case .cancelled: row(.cancelled(CancelledOrder(at: "vor 2 Stunden", reason: nil)))
        case .unknown: row(.unknown)
        }
    }

    private func open(_ cancelling: CancelState, canCancel: Bool = true) -> OrderRowContent {
        let order = OpenOrder(
            shipsIn: "in 5 Stunden",
            canCancel: canCancel,
            cancelling: cancelling
        )
        return row(.open(order))
    }
}
```

`row(_:)` setzt den Zustand in eine feste Zeile ein. Ein Test haelt beides zusammen: Fuer jedes Beispiel gilt
`OrderRowExample(example.content.state) == example`.

Die Kette: neuer Fall im Zustand → `label` und `init` uebersetzen nicht → neuer Fall im Beispiel → `content` uebersetzt
nicht → `OrderRow` uebersetzt nicht → Bild im Katalog. Bilder wie `extreme`, `stale` und `notTurned` sind weitere
Faelle, die `init` nicht liefert. Der Test nimmt sie aus.

Teilt die App ihre Beispieldaten mit einer Web-App, kommen sie aus JSON. `JSONDecoder` vergisst die Reihenfolge
der Schluessel. Soll der Katalog die Zustaende wie in der Datei auflisten, lies ihre Namen zusaetzlich aus dem Text der
Datei. Die Vollstaendigkeit prueft dann ein Test statt des Compilers.

Eine neue View braucht: ihr `enum` mit Beispielen, eine Zeile in `Registry.swift`, auf Wunsch eine `#Preview`.

## Bedienbarkeit

axe gibt es hier nicht. Fuer `ui-look` 20 bringt XCTest `performAccessibilityAudit` mit, ab iOS 17 und macOS 14. Ein
eigenes Testziel startet die Katalog-App je Bild mit `-component`, `-state` und `-appearance` und ruft die Pruefung auf.
Jeder Fund macht den Test rot. Eine Ausnahme nennt der zweite Parameter, eine Funktion, die zu diesem Fund `true`
zurueckgibt.

Fuer `ui-look` 22 stellt `-width narrow` 320 Punkte ein.
Nicht erprobt: Auf keinem Mac ist gemessen, was die Pruefung findet und wie lange sie dauert.

## Bilder

[`catalog-shots.sh`](../templates/scripts/catalog-shots.sh) nimmt jeden Zustand im Simulator auf, hell und dunkel. Die
Liste der Bilder fragt es beim Katalog ab (`-list YES`), es kann also keines fehlen. Ein Bild dauert rund drei
Sekunden; mehrere Simulatoren teilen sich die Bausteine ueber Argumente. Nie zwei Laeufe auf demselben Simulator:
Dann landen Bilder unter dem falschen Namen. Das iPhone 17e ist 390 Punkte breit, das iPhone 17 ist 402.

Ein Mensch oder der Skill `review-ui`, falls vorhanden, sieht sie an. Kein Test vergleicht Pixel: Zwei Laeufe
unterscheiden sich in einzelnen Bildpunkten der glaesernen Knoepfe, eine Pruefsumme meldet das. Rueckfragen folgen der
Umschaltung „dunkel“ im Katalog nicht, deshalb stellt das Skript den Simulator um. `ImageRenderer` taugt dafuer nicht:
Fuer viele Bedienelemente und Container zeichnet er einen Platzhalter.
