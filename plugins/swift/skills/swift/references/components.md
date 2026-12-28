# Bausteine

> Jeder Swift-Block bis auf den in Regel 12 baut so mit Xcode 27.0 auf einem Mac. Unter Linux ist er nicht gebaut.

**1. Schreib Anzeige-Typ und Aktion nach `ShopContent`, die View nach `ShopUI`.** Beide Ordner heissen gleich.

| Datei | Inhalt |
|---|---|
| `ShopContent/Order/OrderRowContent.swift` | `OrderRowContent`, `OrderState`, `OrderRowAction` |
| `ShopContent/Order/OrderRowMapping.swift` | `orderRow(_:now:cancelling:)` |
| `ShopContent/Order/OrderRowExample.swift` | Beispieldaten fuer Katalog und Tests |
| `ShopUI/Order/OrderRow.swift` | der Baustein und seine Teile |

```swift
public struct OrderRowContent: Equatable, Identifiable, Sendable {
    public let id: OrderId
    public let title: String
    public let customer: String
    public let state: OrderState
}

public enum OrderState: Equatable, Sendable {
    case open(OpenOrder)
    case cancelled(CancelledOrder)
    case unknown

    public var label: String {
        switch self {
        case .open: OrderStatus.open.label
        case .cancelled: OrderStatus.cancelled.label
        case .unknown: OrderStatus.unknown.label
        }
    }
}

public struct OpenOrder: Equatable, Sendable {
    public let shipsIn: String
    // Comes from the backend. False locks the button, it does not remove it.
    public let canCancel: Bool
    public let cancelling: CancelState
}

public enum CancelState: Equatable, Sendable {
    case idle
    case sending
    case refused(String)
}

public enum OrderRowAction: Equatable, Sendable {
    case open
    case cancel
}
```

`OpenOrder` ist ein eigenes `struct`, weil ein Teil keinen einzelnen Fall eines `enum` als Typ nennen kann. Ein
`public struct` bekommt seinen `init` nur innerhalb des Moduls von selbst. Schreib ihn aus, sobald ihn ein anderes
Modul braucht.
Pruefung: Der Compiler. Ein `Bool` neben dem `enum` ist im Review ein Befund.

**2. Gib der View `content` und ein `onAction`, ihren Teilen nur den Fall, fuer den sie gelten.**

```swift
public struct OrderRow: View {
    private let content: OrderRowContent
    private let onAction: (OrderRowAction) -> Void

    public init(content: OrderRowContent, onAction: @escaping (OrderRowAction) -> Void) {
        self.content = content
        self.onAction = onAction
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: Tokens.Space.sm) {
            Title(text: content.title, onOpen: { onAction(.open) })
            Text(content.customer)
            switch content.state {
            case .open(let order):
                Actions(order: order, onCancel: { onAction(.cancel) })
            case .cancelled(let order):
                Cancelled(label: content.state.label, order: order)
            case .unknown:
                Text(content.state.label)
            }
        }
    }
}
```

`Actions` sperrt „Stornieren“ mit `.disabled(!order.canCancel)` und zeigt den Knopf weiter (`ui-building`).
Die Teile sind `private struct` in derselben Datei. Nimm `switch` ohne `default`: Ein neuer Fall uebersetzt dann nicht.
Gib Aktionen nicht als `String` und nicht als Closure ueber `.environment` weiter, beides umgeht den Compiler.
Pruefung: Der Compiler, `default` ueber ein eigenes `enum` findet das Review.

**3. Nimm `@State` nur fuer Fluechtiges, immer `private`.** Hover, Fokus und Scrollstand bleiben innen. Alles, was ein
Bild zeigen muss, kommt ueber `content`.
Pruefung: SwiftLint mit `private_swiftui_state`, sonst Review.

**4. Gib einem `@State` seinen Wert entweder an der Deklaration oder im `init` ueber `_x = State(initialValue:)`.** Seit
Xcode 27 ist `@State` ein Makro. Es verwirft `self.x = 2` im `init` still, wenn die Deklaration schon einen Wert hat.
Das gilt auch fuer jedes `Optional`: Es hat ohne Angabe den Wert `nil`. `_x = State(initialValue: 2)` gewinnt immer.

```swift
    @State private var selection: String?

    init(launch: Launch) {
        _selection = State(initialValue: launch.story)
    }
```

Pruefung: Review. Der Compiler schweigt.

**5. Gib jeder Zeile ihre Kennung.** `OrderRowContent` ist `Identifiable`, also genuegt `ForEach(rows)`.
Mit `id: \.offset` springt der Fokus auf die falsche Zeile, wenn oben eine dazukommt.
`id: \.offset` ist nur fuer feste Plaetze ohne eigenen Zustand erlaubt, `id: \.self` nur fuer Texte und Faelle eines
`enum`.
Pruefung: Review.

**6. Verbinde ein Eingabefeld ueber ein `Binding`, das liest, was `content` sagt, und schreibt, indem es meldet.**

```swift
    private var street: Binding<String> {
        Binding(
            get: { form.visible.street },
            set: { onAction(.edit(Address(street: $0, city: form.shown.city))) }
        )
    }
```

Das Feld ruft `set` auch ohne Aenderung auf, etwa wenn es den Fokus bekommt. Deshalb vergleicht `AddressForm.edit` mit
dem gezeigten Stand. Der Cursor bleibt stehen, auch mitten im Wort und bei schnellem Tippen.

Sperr ein Feld waehrend des Sendens mit `.disabled`. Lehnt nur das Modell die Eingabe ab, zeigt das Feld den getippten
Text trotzdem an. `.disabled` nimmt dem Feld aber den Fokus. Merk ihn beim Absenden und gib ihn danach zurueck:

```swift
        .onChange(of: form.isBusy) {
            if !form.isBusy, let left { focused = left }
        }
```

`focused` ist ein `@FocusState`, `left` ein `@State`, das `send` mit `left = focused` setzt.

Zeigt das Feld etwas anderes als den getippten Text, etwa eine Zahl, haelt es den Text in `@State` und uebernimmt den
Wert von aussen nur, wenn er dem Getippten widerspricht. Sonst wird aus „1.“ sofort „1“.
Pruefung: Test des Formulars in [data](data.md). Einer im Fenster sendet und findet den Fokus danach wieder im Feld.
Zahlenfelder probiert das Review aus.

**7. Frag mit `.alert` nach und zeig Senden und Ablehnung am Datensatz.** Das System schliesst ihn nach jeder Aktion und
uebernimmt danach keinen neuen Inhalt. Eine Frage, die beim Senden offen bleibt, geht damit nicht.

```swift
        .alert(
            content.question?.title ?? "",
            isPresented: isAsking,
            presenting: content.question
        ) { question in
            Button("Stornieren", role: .destructive) { report(.confirmCancel(question.id)) }
            Button("Abbrechen", role: .cancel) {}
        }
```

```swift
    private var isAsking: Binding<Bool> {
        Binding(
            get: { content.question != nil },
            set: { if !$0 { report(.closeQuestion) } }
        )
    }
```

`report` merkt sich den Druck fuer Regel 10 und ruft `onAction`. `closeQuestion` kommt auch nach „Stornieren“, weil das
System erst die Aktion ausfuehrt und dann schliesst, auf iPhone und iPad sogar zweimal. Das Modell darf damit nichts
abbrechen.

Nimm nicht `confirmationDialog`: Auf iPhone und iPad fehlt ihm der Knopf „Abbrechen“, und wer daneben tippt, bricht ab.
Ein `.alert` zeigt ueberall beide Knoepfe und bleibt beim Tippen daneben stehen.
Muss die Frage mehr zeigen, nimm `.sheet` mit einem eigenen Baustein.
Pruefung: Test des Modells: erst `confirmCancel`, dann `closeQuestion`, die Anfrage laeuft weiter. Der Test durch
die App findet „Abbrechen“ in der Frage.

**8. Leg ein Formular mit Entwurf in ein `.sheet` und sperr das Verlassen.** Bei einer Seite im `NavigationStack`
laesst sich die Geste „Zurueck“ nur abschalten, nicht nachfragen.

| Weg hinaus | Mittel |
|---|---|
| Blatt herunterziehen, daneben klicken, Escape auf dem Mac | `.interactiveDismissDisabled(form.isEdited)` |
| Knopf „Abbrechen“ | meldet `.close`, das Modell stellt die Frage |
| Fenster schliessen | `.dismissalConfirmationDialog(…, shouldPresent: form.isEdited)`, macOS 15 und iOS 27 |

Pruefung: Review probiert alle drei Wege.

**9. Nimm Farben, Schrift, Abstaende und Groessen aus `Tokens`, jede Farbe mit Hell und Dunkel.** Klickbares ist ein
`Button`, nie `onTapGesture`. Ein Knopf nur mit Symbol bekommt `accessibilityLabel`.
Klickflaeche: 44 x 44 auf iPhone und iPad, 32 x 32 auf dem Mac. Die Plattform entscheidet, nicht die Breite.
Pruefung: SwiftLint findet feste Farben. Feste Abstaende zaehlt ein Test: Er liest die Quelldateien von `ShopUI`
und sucht Zahlen in `spacing:`, `.frame(…)` und `.padding(…)`. Eine Restliste nennt je Datei die erlaubte Zahl, sie darf
nur sinken, und eine neue Datei beginnt bei null. Eine Vorlage fuer diesen Test gibt es hier nicht.

**10. Ruf den Fokus auf den Titel der Seite, wenn der gedrueckte Knopf verschwindet, und wenn sie sich oeffnet.** Ohne
eigenes Zutun springt er auf das naechste Bedienelement, etwa die Zeile darunter.

```swift
/// The title of a page, which can take the focus. Does not decide when, the page does. For other headings use `Text`.
struct PageTitle: View {
    let text: String
    // Each new value calls the focus here.
    let calls: Int
    @FocusState private var isFocused: Bool
    @AccessibilityFocusState private var isSpoken: Bool

    var body: some View {
        Text(text)
            .font(.title2)
            .accessibilityAddTraits(.isHeader)
            .focusable()
            .focused($isFocused)
            .accessibilityFocused($isSpoken)
            .onAppear(perform: focus)
            .onChange(of: calls, focus)
    }

    private func focus() {
        isFocused = true
        isSpoken = true
    }
}
```

Die Seite merkt sich den letzten Druck und fragt `content`, ob es den Knopf noch gibt:

```swift
        .onChange(of: content) {
            guard let pressed, !content.offers(pressed) else { return }
            self.pressed = nil
            titleCalls += 1
        }
```

- `offers(_:)` ist eine reine Funktion in `ShopContent`, ihr Test laeuft unter Linux.
- Merk nur Aktionen, deren Knopf verschwinden kann, und vergiss sie bei der naechsten. Sonst holt eine fremde Aenderung
  oder das Blaettern den Fokus weg.
- `@FocusState` gilt fuer die Tastatur, `@AccessibilityFocusState` fuer VoiceOver. Setz beide.
- Gib einem Knopf kein `.focusable()`: Er nimmt dann den Fokus, reagiert auf dem Mac aber nicht auf Leer- und
  Eingabetaste.
- Beim Schliessen des Blatts ruft die Seite den Titel selbst: `content.isCovered` sagt, ob eine Bestellung offen ist.
- Auf iPhone und iPad wirkt der Fokus der Tastatur ebenso. Nicht gemessen ist, ob er nach „Abbrechen“ in der Rueckfrage
  wieder auf „Stornieren“ steht und was VoiceOver vorliest.

Pruefung: Test von `offers`. Tests im Fenster druecken den Knopf, nehmen ihn weg und finden den Fokus auf dem Titel.
Einer nimmt einen Knopf weg, den niemand gedrueckt hat, und der Fokus bleibt.

**11. Nimm Knopf und Eingabefeld von SwiftUI und halt ihr Aussehen einmal in `ShopUI/Shared`.** Das sind hier die
Grundbausteine aus `ui-building` 9. Fuer den Knopf ist es ein `ButtonStyle`, er liest `isEnabled` aus `@Environment` und
zeigt daran die Sperre. Eine eigene View entsteht nur, wo SwiftUI nichts mitbringt. Sie bekommt einfache Werte und ein
`@ViewBuilder`, keinen Typ aus `ShopContent`.
Beispiel: `PageTitle` aus Regel 10 bekommt `text` und `calls`.
Der Kommentar aus `ui-building` 10 steht als `///` ueber der View. Der Katalog zeigt ihn nicht, er steht nur im Code.
Fuer den Katalog braucht sie trotzdem ein `enum` mit Beispielen. Es liegt in `ShopContent/Shared`.
Pruefung: Review. Ein Knopf mit eigenen Farben ausserhalb dieses Stils ist ein Befund.

**12. Sag mit `AccessibilityNotification.Announcement` an, was `ui-look` 21 verlangt.** Eine Rolle wie im Web gibt es
nicht. Die Seite sagt den Text an, sobald er sich in `content` aendert:

```swift
        .onChange(of: content.status) {
            if let status = content.status {
                AccessibilityNotification.Announcement(status).post()
            }
        }
```

`status` ist ein Text aus der Uebersetzung, etwa „Naechste Seite laedt“ oder der Grund eines Fehlers. Geht der Fokus
nach Regel 10 auf den Titel, sag nicht dasselbe noch einmal an.
Dieser Block ist auf keinem Mac gebaut.
Pruefung: Ein Test der Uebersetzung liest `status` je Beispiel. Ob VoiceOver es vorliest, probiert das Review aus.

**13. Nimm fuer die Felder aus `ui-fields`, was die Plattform mitbringt.**

| Feld | Mittel |
|---|---|
| bis 5 Werte | `Picker` mit `.segmented` oder `.inline` |
| ab 6 Werten | eigene Seite oder Blatt mit `List` und `.searchable(text:)`. Ein `Picker` hat keine Suche. |
| Suche im Text | `localizedStandardContains`, es ignoriert Gross und Klein und Akzente |
| Datum | `DatePicker` |
| Telefon | `.keyboardType(.phonePad)` und `.textContentType(.telephoneNumber)`, angezeigt als `Link` auf `tel:` |
| Datei, Foto | `.fileImporter`, `PhotosPicker` |
| Tabelle | `Table` auf Mac und iPad, auf dem iPhone eine `List` mit einem Block je Zeile |

Apple zeichnet Flaggen als Emoji. In einer App nur fuer Apple reicht es, mit `.accessibilityHidden(true)`.
Nicht erprobt: Dafuer ist auf keinem Mac etwas gebaut.
Pruefung: Review nur mit der Tastatur auf dem Mac und mit VoiceOver.
