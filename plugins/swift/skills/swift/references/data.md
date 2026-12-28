# Daten

> Jeder Swift-Block baut so mit Xcode 27.0 auf einem Mac. Unter Linux ist er nicht gebaut. Ausnahme ist, was zur
> abgelaufenen Sitzung und in Regel 15 dazukam: `AddressForm` ist damit unter Linux getestet, der Rest nirgends gebaut.

**1. Halt die Serverdaten eines Bereichs in genau einem `@Observable`-Modell.** Es ersetzt den Query-Cache: Es liest,
haelt den letzten Stand, erneuert ihn und meldet jede Aenderung an die View.

```swift
@MainActor @Observable
public final class OrdersModel {
    public typealias Sleep = @Sendable (Duration) async throws -> Void

    private enum Reading {
        case loading
        case failed
        case denied
        case read(Read)
    }

    private struct Read {
        let place: OrdersPlace
        let answer: OrderPage
        let at: Date
    }

    private var reading = Reading.loading
    private var isStale = false
    private var place = OrdersPlace()
    @ObservationIgnored private var running: Task<Void, Never>?
    private var asked: OrderId?
    public private(set) var opened: OrderId?
    private var cancelling: [OrderId: CancelState] = [:]
    // What each page answered, so that a way back shows it at once while it is read again.
    @ObservationIgnored private var kept = Recent<OrdersPlace, Read>(limit: 8)

    private let orders: OrdersClient
    private let sleep: Sleep
    private let now: @Sendable () -> Date

    public init(
        orders: OrdersClient,
        sleep: @escaping Sleep,
        now: @escaping @Sendable () -> Date
    ) {
        self.orders = orders
        self.sleep = sleep
        self.now = now
    }

    public var content: OrdersPageContent {
        OrdersPageContent(
            filter: place.filter,
            state: state,
            question: question,
            isCovered: opened != nil
        )
    }

    public func follow() async {
        await readRepeatedly(every: .seconds(300), sleep: sleep) { [weak self] in await self?.read() }
    }

    // A list has no version: a new read ends the one before, whose answer then counts for nothing.
    func read() async {
        running?.cancel()
        let mine = Task { await readPlace() }
        running = mine
        await withTaskCancellationHandler {
            await mine.value
        } onCancel: {
            mine.cancel()
        }
    }

    private func readPlace() async {
        let wanted = place
        do throws(ShopFailure) {
            let read = Read(
                place: wanted,
                answer: try await orders.page(wanted),
                at: now()
            )
            guard !Task.isCancelled else { return }
            kept[wanted] = read
            reading = .read(read)
            isStale = false
        } catch {
            guard !Task.isCancelled else { return }
            fail(error)
        }
    }
}
```

- `private(set)` oder `private` an jedem Feld. Veraendern darf nur das Modell.
- `content` ist berechnet und ruft die reine Funktion aus `ShopContent`. `now` ist die Zeit des letzten Lesens
  (`read.at`).
- Uhr und Warten kommen von aussen, sonst lassen sich die fuenf Minuten nicht testen.
- Der Cache liegt nur im Speicher und ist begrenzt.
- `opened` ist die geoeffnete Bestellung. Der Container bindet daran das Blatt.

Pruefung: Test des Modells unter Linux, siehe [checks](checks.md).

**2. Brich ein laufendes Lesen ab, bevor du neu liest, und pruef nach jedem `await` auf den Abbruch.** Eine Liste hat
keine Version, an der sich eine alte Antwort erkennen liesse. `cancel()` allein genuegt nicht: Eine Antwort, die schon
unterwegs ist, kommt trotzdem an, deshalb steht `!Task.isCancelled` davor. Ein Vergleich der Seite (`wanted == place`)
genuegt auch nicht: Beginnt das Neulesen vor dem Stornieren und antwortet danach, steht die Bestellung wieder als offen
da, auf derselben Seite.
Was eine Version hat, vergleicht sie, siehe `AddressForm.read` in Regel 10.
Pruefung: Zwei Tests halten die Antwort fuer Seite 1 zurueck. Der eine blaettert auf 2, der andere storniert, dann
lassen sie sie los.

**3. Behalt den Stand bei einem Fehler, ausser der Nutzer darf ihn nicht mehr sehen.**

```swift
    private func fail(_ failure: ShopFailure) {
        switch failure {
        case .denied, .signedOut:
            kept.removeAll { _, _ in true }
            reading = .denied
        case .noConnection, .unreadable, .refused, .versionConflict:
            if case .read = reading {
                isStale = true
            } else {
                reading = .failed
            }
        }
    }
```

Eine leere Liste behaelt beim Wechsel des Filters nichts: Das Modell zeigt dann `.loading`, denn „Keine Treffer“ gehoert
zum alten Filter.
Pruefung: Ein Test je Fehler.

**4. Lies nach dem Speichern den ganzen Bereich neu: gemerkte Seiten verwerfen, die gezeigte lesen.** Das entspricht
`invalidate(ordersKey)`. Zeigen zwei Bereiche dieselben Daten, ruft der Container beide Modelle.
Pruefung: Test des Modells. Der Ersatz liefert nach dem Stornieren eine andere Liste, und das Modell zeigt sie.

**5. Lass den Container nur verbinden.** Er liegt im App-Ziel. Die Modelle entstehen einmal in `App.init` und werden
weitergereicht. Entsteht ein Modell im `init` einer View, baut SwiftUI es bei jedem Zeichnen neu und wirft alle bis auf
das erste weg, auch mit `_model = State(initialValue:)`. Nur ein Wert an der Deklaration von `@State` entsteht einmal.
Braucht ein Modell eine Kennung aus dem `init`, etwa in einem Blatt, darf sein eigener `init` nichts bewirken.

```swift
struct OrdersArea: View {
    let model: OrdersModel

    var body: some View {
        OrdersPage(content: model.content) { model.act($0) }
            .task { await model.follow() }
    }
}
```

Wie das Lesen ruht, solange die Szene nicht zu sehen ist, steht in Regel 15.

`.task` bricht ab, wenn die View verschwindet, und beginnt neu, wenn sie wiederkommt. Das gilt beim Wechsel des Tabs
ueberall, beim Weiterblaettern im `NavigationStack` nur auf iPhone und iPad. Auf dem Mac laeuft die verdeckte Seite
weiter: Dort liest sie nach der Rueckkehr nicht von selbst neu. Haengt das Lesen an einer Kennung, nimm
`.task(id: orderId)`.
Pruefung: Review. Ein Container mit eigener Entscheidung ist ein Befund.

**6. Behandle jede Aktion in einem `switch` ohne `default`.**

```swift
    public func act(_ action: OrdersPageAction) {
        switch action {
        case .open(let id):
            guard !isTurning else { return }
            opened = id
        case .askCancel(let id):
            guard !isTurning else { return }
            asked = id
        case .closeQuestion:
            asked = nil
        case .confirmCancel(let id):
            guard !isTurning, cancelling[id] != .sending else { return }
            asked = nil
            cancelling[id] = .sending
            Task { await cancel(id) }
        case .turn(let next):
            go(to: OrdersPlace(filter: place.filter, page: next))
        case .filter(let filter):
            go(to: OrdersPlace(filter: filter))
        case .resetFilter:
            go(to: OrdersPlace())
        case .retry:
            if isTurning { isStale = false }
            Task { await read() }
        }
    }
```

- Setz `.sending` vor dem `Task`, also vor dem ersten `await`. Sonst schickt ein zweiter Tipp eine zweite Anfrage.
- `isTurning` ist berechnet: `read.place != place`. So bleibt die Sperre von selbst, wenn das Blaettern scheitert, und
  endet mit der genannten Seite oder dem Weg zurueck.
- Sie wirkt im Modell und mit `.disabled(orders.isTurning)` an der Liste. Blaettern, Filter und „Erneut versuchen“
  liegen ausserhalb der Liste.
- „Naechste Seite laedt“ steht da, solange `staleSince` fehlt. Ist das Blaettern gescheitert, steht dort „Keine
  Verbindung, Stand von 14:02“.

Pruefung: Ein Test tippt zweimal. Der Ersatz lehnt das zweite Stornieren mit 409 ab, die Zeile zeigt aber weiter „Wird
storniert“ und nie eine Ablehnung. Zwei weitere blaettern, einmal mit und einmal ohne Antwort, melden Aktionen aus der
alten Zeile und sehen weder Rueckfrage noch Blatt. Einer im Fenster klickt in die alten Zeilen.

**7. Nenn Fehler mit `throws(…)` und behandle jeden Fall.** `do throws(ShopFailure) { … } catch { … }` gibt `error` den
genauen Typ. Ohne die Angabe am `do` kann er bei mehreren Aufrufen zu `any Error` werden.

```swift
public enum ShopFailure: Error, Equatable, Sendable {
    case denied
    case signedOut
    case noConnection
    case refused([FieldError])
    case versionConflict
    case unreadable
}
```

Den Konflikt erkennt genau eine Stelle, der Zugriff auf die Route. Jede andere Ablehnung behaelt den Text des Backends,
auch bei 503:

```swift
    private func accepted(_ response: HttpResponse) throws(ShopFailure) -> Data {
        switch response {
        case .noConnection: throw .noConnection
        case .answered(200..<300, let body): return body
        case .answered(401, _): throw .signedOut
        case .answered(403, _): throw .denied
        case .answered(_, let body):
            guard let answer = try? decoder.decode(ErrorAnswer.self, from: body) else { throw .unreadable }
            throw answer.code == "version_conflict" ? .versionConflict : .refused(answer.errors)
        }
    }
```

Pruefung: Der Compiler. Ein Test beantwortet das Speichern mit 409 ohne Code und sieht eine Ablehnung, keinen Konflikt.

**8. Gib jeder Kennung ihren eigenen Typ.**

```swift
public struct OrderId: RawRepresentable, Hashable, Codable, Sendable {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }
}
```

In JSON bleibt das ein einfacher Text.
Pruefung: Der Compiler lehnt eine Kundennummer an der Stelle einer Bestellnummer ab.

**9. Lies mit `Codable` tolerant.** Unbekannte Felder ueberspringt `JSONDecoder` von selbst, unbekannte Eintraege und
Werte nicht.

```swift
public struct OrderPage: Decodable, Equatable, Sendable {
    @LossyList public private(set) var orders: [Order]
    public let total: Int
}

public enum OrderStatus: String, CaseIterable, FallbackValue {
    case open, cancelled
    case unknown

    public static let fallback = Self.unknown
}
```

`page.$orders` ist die Zahl der uebersprungenen Eintraege. Ist sie groesser als null, loggt der Zugriff auf die Route
sie ohne Werte. Eine Liste, die die App zurueckschreibt, bleibt ein einfaches Array.
Pruefung: Ein Test liest jedes Beispiel des Vertrags, dazu mit fremdem Feld, fremdem Eintrag und fremdem Wert.

**10. Halt ein Formular als reinen Wert in `ShopContent`.** So laeuft der Bausteintest aus dem Kern ohne Oberflaeche.

```swift
public struct AddressDraft: Equatable, Sendable {
    public let address: Address
    // The text and version the typing began with.
    public let begun: VersionedAddress
}

// The newer state beside the entry. Until it could be read, the one read before stands there, if there is any.
public enum AddressConflict: Equatable, Sendable {
    case read(VersionedAddress)
    case unread(VersionedAddress?)
    case reading(VersionedAddress?)

    public var current: VersionedAddress? {
        switch self {
        case .read(let current): current
        case .unread(let known), .reading(let known): known
        }
    }
}

public struct AddressForm: Equatable, Sendable {
    public private(set) var stored: VersionedAddress
    public private(set) var draft: AddressDraft?
    public private(set) var save = SaveState.editing
    public private(set) var conflict: AddressConflict?
    public private(set) var isAskingToDiscard = false
    public private(set) var isSignedOut = false

    public var shown: Address { draft?.address ?? stored.address }
    // What the fields show. Signed out, only typed text may: what still equals the server's stays hidden.
    public var visible: Address {
        guard isSignedOut else { return shown }
        let begun = draft?.begun.address ?? stored.address
        return Address(
            street: shown.street == begun.street ? "" : shown.street,
            city: shown.city == begun.city ? "" : shown.city
        )
    }
    public var version: Int { draft?.begun.version ?? stored.version }
    public var isEdited: Bool { draft != nil }
    public var isBusy: Bool {
        if case .reading = conflict { return true }
        return save == .sending || isSignedOut
    }

    public init(stored: VersionedAddress) {
        self.stored = stored
    }

    // Every answer passes here, so a late one never replaces a newer state.
    public mutating func read(_ server: VersionedAddress) {
        guard server.version > stored.version else { return }
        stored = server
        if conflict != nil { conflict = .read(server) }
    }

    public mutating func edit(_ address: Address) {
        guard !isBusy, address != shown else { return }
        save = .editing
        let begun = draft?.begun ?? stored
        if address == begun.address {
            dropDraft()
        } else {
            draft = AddressDraft(address: address, begun: begun)
        }
    }

    public mutating func saved(_ server: VersionedAddress) {
        read(server)
        dropDraft()
        save = .saved
    }

    // The user's own change is no conflict, but only if it builds on the version the typing began with.
    public mutating func changed(_ server: VersionedAddress, from version: Int) {
        read(server)
        save = .editing
        guard let draft, draft.begun.version == version else { return }
        self.draft = AddressDraft(address: draft.address, begun: server)
    }

    public mutating func conflicted(with current: VersionedAddress) {
        // Our own text is there already: the answer to an earlier attempt got lost.
        if current.address == draft?.address.trimmed { return saved(current) }
        read(current)
        conflict = .read(stored)
        save = .editing
    }

    // The entry keeps its old version, so nothing is overwritten.
    public mutating func conflictedUnread() {
        conflict = .unread(conflict?.current)
        save = .editing
    }

    public mutating func readCurrent() {
        conflict = .reading(conflict?.current)
    }

    public mutating func keepDraft() {
        guard let draft, case .read(let current) = conflict else { return }
        self.draft = AddressDraft(address: draft.address, begun: current)
        self.conflict = nil
        save = .editing
    }

    // The draft keeps its text and version, so that it can be sent once the same person is back.
    public mutating func signedOut() {
        isSignedOut = true
        conflict = nil
        save = .editing
    }

    public mutating func signedIn() {
        isSignedOut = false
    }

    private mutating func dropDraft() {
        draft = nil
        conflict = nil
    }
}
```

- `mutating` ist hier erlaubt: Der Wert gehoert dem Modell, niemand sonst sieht die Aenderung.
- Jede Antwort geht durch `read`, auch die auf das Speichern. Nur dort steht der Vergleich der Version.
- Heb die Version des Entwurfs nie auf die eines spaeteren Lesens. Sonst ueberschreibst du die andere Aenderung still.
- Die eigene Aktion schickt die Version mit, auf der sie aufsetzt. `changed(_:from:)` hebt den Entwurf nur, wenn er bei
  genau dieser begann. Beispiel: „Abstellen erlaubt“ macht aus 7 die 8, das Speichern schickt danach 8.
- Solange eine Aktion oder das Lesen nach dem Konflikt laeuft, sperrt `isBusy` auch die anderen.
- „Speichern“ bleibt neben einem Konflikt bedienbar.
- Nach `.versionConflict` liest das Modell neu und ruft `conflicted(with:)`, solange bleibt `.sending`. Scheitert das
  Lesen, ruft es `conflictedUnread()`. „Erneut versuchen“ meldet `.readCurrent`, das liest nur.
- `trimmed` bereinigt wie das Backend. Tut es mehr, vergleich genauso. Was du vergisst, wird nur zur Rueckfrage.
- Fehlt die Antwort, sag nicht „nicht gespeichert“. Beispiel: „Keine Antwort. Bitte noch einmal versuchen.“
- Was nur `save` oder `isAskingToDiscard` setzt, etwa `send` und `askToDiscard`, steht in einer `extension` derselben
  Datei.
- Ein anderer Datensatz bekommt ein neues Modell: `let id: OrderId`, kein `var`. Der Container liegt in
  `.sheet(item:)`, das baut ihn je Kennung neu.

- Bei `.signedOut` ruft das Modell `signedOut()` und merkt sich, ob es gerade speicherte (Regel 14). Ohne Entwurf
  schliesst es das Blatt.

Pruefung: Tests des Werts: Abmelden mit Entwurf, Neulesen mitten in der Eingabe, zurueckgenommener Text, eigene Aktion
mit und ohne fremde Aenderung davor, spaete Antwort, eigener Text im Konflikt, beide Auswege. Tests des Modells: ein 503
nach dem Konflikt, ein 503 beim Lesen danach und ein 409 nach einer verlorenen Antwort, bei dem das Lesen den eigenen
Text liefert. Einer tippt bei 4711 und oeffnet 4712, im Modell und durch die App.

**11. Stell die Aussenwelt hinter ein Protokoll in `ShopModel` und erfuell es im App-Ziel.** Das betrifft Netz,
Keychain, Dateien und Benachrichtigungen. `OrdersClient` baut Pfad und Anfrage selbst und ist kein Protokoll.

```swift
public protocol HttpTransport: Sendable {
    func send(_ request: HttpRequest) async -> HttpResponse
}
```

Der Adapter baut eine `URLSession` fuer alle Anfragen, ohne Cookies und Cache und mit Zeitlimit:

```swift
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieStorage = nil
        configuration.urlCache = nil
        // The first limit starts anew with every byte, so only the second one ends an answer that trickles.
        configuration.timeoutIntervalForRequest = 8
        configuration.timeoutIntervalForResource = 10
        configuration.waitsForConnectivity = false
        session = URLSession(configuration: configuration)
```

- `timeoutIntervalForRequest` allein genuegt nicht: Troepfelt die Antwort Byte fuer Byte, laeuft sie ohne Ende weiter.
  `timeoutIntervalForResource` ohne Angabe sind sieben Tage.
- Das Hochladen einer Datei braucht eine eigene `URLSession` mit laengerem `timeoutIntervalForResource`, sonst endet es
  nach zehn Sekunden (`ui-data` 14).
- Mit `waitsForConnectivity = true` wartet die Seite ohne Netz stumm bis zum Zeitlimit, statt sich sofort zu melden.
- Tokens liegen im Keychain, `kSecAttrSynchronizable` ist `false`. `http` ist nur im Debug-Bau erlaubt.
- Abmelden beendet erst die Sitzung am Server und loescht dann den Eintrag, siehe `security` 11. Ohne Netz loescht
  es ihn trotzdem.
- Dateien mit Personendaten bekommen `isExcludedFromBackup` und eine Schutzklasse.
- Logg mit `os.Logger`. Werte bleiben privat, `privacy: .public` nur an festen Woertern.

Pruefung: SwiftLint findet `URLSession` ausserhalb des Adapters. Ein Test durch die App startet einen Server, der nie
antwortet, und liest nach hoechstens 15 Sekunden „lassen sich gerade nicht laden“. Sonst Review: `ShopModel` importiert
kein `Security`.

**12. Leite den Filter aus `OrderStatus` ab und leg das Wort je Wert daneben.** Beides liegt in `ShopContent`.

```swift
// The one word for each status; the filter and the row read it here.
extension OrderStatus {
    var label: String {
        switch self {
        case .open: "Offen"
        case .cancelled: "Storniert"
        case .unknown: "Unbekannt"
        }
    }
}
```

```swift
// What the list can be narrowed to. A new status reaches the picker by itself.
public enum OrderFilter: Hashable, CaseIterable, Sendable {
    case all
    case only(OrderStatus)

    public static let allCases = [.all] + OrderStatus.allCases.filter { $0 != .fallback }.map(OrderFilter.only)

    public var label: String {
        switch self {
        case .all: "Alle"
        case .only(let status): status.label
        }
    }
}
```

- Die Auswahl zeigt `allCases` und `$0.label`. Die Zeile liest dasselbe Wort ueber `OrderState.label`, denn `ShopUI`
  kennt `OrderStatus` nicht.
- Filter und Seite sind zusammen ein Wert, `OrdersPlace`. Er ist auch der Schluessel des Caches.
- Ein neuer Filter beginnt auf Seite 1.
- „Filter zuruecksetzen“ ist eine eigene Aktion, nicht `.filter(.all)`: Nur bei ihr verschwindet der Knopf, siehe
  Regel 10 in [components](components.md).

Pruefung: Der Compiler, ein neuer Status uebersetzt nicht ohne Wort und steht danach von selbst im Filter. Ein Test
filtert von Seite 2 aus.

**13. Lass Modelle auf dem `MainActor` und alles andere ohne Bindung.** Schreib `@MainActor` an das Modell, statt es
fuer das ganze Paket vorzugeben. Teurer Text wird in einer `nonisolated` Funktion mit `@concurrent` gerechnet, nicht
in `Task.detached`: Der uebernimmt den Abbruch nicht. `@unchecked Sendable` braucht einen Grund im Kommentar,
geteilter Zustand ausserhalb eines Actors liegt in einem `Mutex`.
Pruefung: Der Compiler im Sprachmodus 6, sonst Review.

**14. Halt in einem `SessionModel` fest, wer angemeldet ist, und zeig bei `.signedOut` die Anmeldung (`ui-forms` 21).**
Jedes Modell meldet ihm `.signedOut`, und alle anderen verwerfen ihren Stand wie in Regel 3. Nur `AddressForm` behaelt
den Entwurf.

| Es meldet sich an | Das `SessionModel` |
|---|---|
| dieselbe Person | laesst alle Modelle neu lesen. Das Formular ruft `signedIn()` und sendet ein angefangenes Speichern noch einmal. |
| jemand anderes | baut alle Modelle neu. Das ersetzt das Neuladen der Seite, der Entwurf ist weg. |

Die Anmeldung liegt ueber dem Blatt mit dem Formular, also haengt ihr `.sheet` an dessen Inhalt, nicht an der Seite
darunter.
Pruefung: Tests des Modells mit dem Ersatz am Netz: 401 auf das Speichern, dann dieselbe und dann eine andere Person.

**15. Lies nur, solange die Szene sichtbar ist, und lies neu, wenn sie es wieder wird (`ui-data` 15).** `.background`
heisst in `scenePhase`, dass die Szene nicht zu sehen ist. Der Container haengt das Lesen daran:

```swift
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        OrdersPage(content: model.content) { model.act($0) }
            .task(id: scenePhase == .background) {
                guard scenePhase != .background else { return }
                await model.follow()
            }
    }
```

`follow()` liest sofort und danach alle fuenf Minuten, weil Bestellungen sich ohne Zutun des Nutzers aendern. Ob das
Netz wieder da ist, meldet `NWPathMonitor` im App-Ziel hinter einem Protokoll nach Regel 11, das Modell liest dann neu.
Pruefung: Review auf dem Geraet: App in den Hintergrund und zurueck, die Liste liest neu.
