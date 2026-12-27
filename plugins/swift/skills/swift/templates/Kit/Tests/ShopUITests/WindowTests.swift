#if canImport(AppKit)
import AppKit
import ShopContent
import ShopTestSupport
import ShopUI
import SwiftUI
import Testing

@MainActor @Observable
private final class Reported {
    var form = AddressFormExample.editing.content
    var forms: [AddressFormAction] = []
    var rows: [OrderRowAction] = []
    var page: [OrdersPageAction] = []
}

// Transparent, so nothing flashes; ordered in without activating, because a click reaches no window that is not shown.
// No permission is needed.
@MainActor
private func window(_ view: some View) -> NSWindow {
    let window = NSWindow(
        contentRect: NSRect(
            x: 0,
            y: 0,
            width: 390,
            height: 600
        ),
        styleMask: [.borderless],
        backing: .buffered,
        defer: false
    )
    window.isReleasedWhenClosed = false
    window.contentView = NSHostingView(rootView: view)
    window.alphaValue = 0
    window.orderFrontRegardless()
    window.layoutIfNeeded()
    return window
}

@MainActor
private func descendants(_ view: NSView) -> [NSView] {
    view.subviews.flatMap { [$0] + descendants($0) }
}

@MainActor
private func click(_ point: NSPoint, in window: NSWindow) throws {
    for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
        let event = try #require(
            NSEvent.mouseEvent(
                with: type,
                location: point,
                modifierFlags: [],
                timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber,
                context: nil,
                eventNumber: 0,
                clickCount: 1,
                pressure: 1
            )
        )
        window.sendEvent(event)
    }
}

// Clicks down the left edge, where the buttons of the rows stand.
@MainActor private func actionsOfTheRows(_ example: OrdersPageExample) throws -> [OrdersPageAction] {
    let reported = Reported()
    let window = window(OrdersPage(content: example.content) { reported.page.append($0) })
    for y in stride(
        from: 60,
        to: 540,
        by: 12
    ) {
        try click(NSPoint(x: 40, y: y), in: window)
    }
    window.close()
    return reported.page
}

private struct Living: View {
    @Bindable var reported: Reported

    var body: some View {
        AddressFormView(form: reported.form) { action in
            reported.forms.append(action)
            if action == .save { reported.form.send() }
        }
    }
}

@MainActor @Observable
private final class Shown {
    var orders = OrdersPageExample.asking.content
    var address = AddressPageContent.form(AddressFormExample.conflict.content)
}

private struct Orders: View {
    let shown: Shown
    let onAction: (OrdersPageAction) -> Void

    var body: some View { OrdersPage(content: shown.orders, onAction: onAction) }
}

private struct AddressSheet: View {
    let shown: Shown
    let onAction: (AddressPageAction) -> Void

    var body: some View { AddressPage(content: shown.address, onAction: onAction) }
}

// The title has the focus of a new page, so what holds it then is the title.
@MainActor private func title(of window: NSWindow) async throws -> NSRect {
    try await until("the title") { focus(in: window) != nil }
    return try #require(focus(in: window))
}

@MainActor private func focus(in window: NSWindow) -> NSRect? {
    window.layoutIfNeeded()
    return (window.firstResponder as? NSView).map { $0.convert($0.bounds, to: nil) }
}

@MainActor private func alertButton(_ title: String, in window: NSWindow) -> NSButton? {
    window.attachedSheet?.contentView.flatMap { content in
        descendants(content).compactMap { $0 as? NSButton }.first { $0.title == title }
    }
}

private func filled(isCovered: Bool) -> OrdersPageContent {
    OrdersPageContent(
        filter: .all,
        state: OrdersPageExample.filled.content.state,
        question: nil,
        isCovered: isCovered
    )
}

// Clicks up the left edge until the button reports. It stops before the fields: a click into one waits for the mouse.
@MainActor private func press(in window: NSWindow, until isReported: () -> Bool) throws {
    for y in stride(
        from: 8,
        to: 540,
        by: 8
    ) where !isReported() {
        try click(NSPoint(x: 40, y: y), in: window)
    }
    #expect(isReported())
}

// One after the other: they share the main thread, and each wait has its limit.
@MainActor @Suite(.serialized)
struct WindowTests {
    @Test func aClickOnCancelIsReported() async throws {
        let reported = Reported()
        var frame = CGRect.zero
        let window = window(
            OrderRow(content: OrderRowExample.open.content) { reported.rows.append($0) }
                .onGeometryChange(for: CGRect.self) {
                    $0.frame(in: .global)
                } action: {
                    frame = $0
                }
                .frame(
                    maxWidth: .infinity,
                    maxHeight: .infinity,
                    alignment: .topLeading
                )
        )
        for _ in 0..<20 where frame == .zero { await Task.yield() }
        let height = try #require(window.contentView).bounds.height
        // "Stornieren" is the last line of the row.
        try click(NSPoint(x: frame.minX + 20, y: height - frame.maxY + 16), in: window)
        #expect(reported.rows == [.cancel])
        window.close()
    }

    @Test func typingIntoTheStreetIsReported() async throws {
        let reported = Reported()
        let window = window(AddressFormView(form: reported.form) { reported.forms.append($0) })
        let content = try #require(window.contentView)
        let field = try #require(descendants(content).compactMap { $0 as? NSTextField }.first)
        #expect(window.makeFirstResponder(field))
        let editor = try #require(field.currentEditor() as? NSTextView)
        editor.insertText("x", replacementRange: NSRange(location: 0, length: 0))
        #expect(reported.forms.contains(.edit(Address(street: "xHafenstraße 2", city: "Köln"))))
        window.close()
    }

    @Test func theOldRowsTakeNoClickWhileTheNextPageLoads() throws {
        let id = OrderRowExample.open.content.id
        #expect(try actionsOfTheRows(.filled).contains(.askCancel(id)))
        #expect(try actionsOfTheRows(.turning) == [])
        // Turning has failed: only the way out takes a click.
        let left = try actionsOfTheRows(.notTurned)
        #expect(!left.isEmpty && left.allSatisfy { $0 == .retry })
    }

    @Test func theFocusIsBackInTheFieldAfterSending() async throws {
        let reported = Reported()
        let window = window(Living(reported: reported))
        let content = try #require(window.contentView)
        let field = try #require(descendants(content).compactMap { $0 as? NSTextField }.first)
        // SwiftUI takes the focus away again while the window settles, so it must stay for some turns in a row.
        var turns = 0
        try await until("the field to keep the focus") {
            window.layoutIfNeeded()
            turns = field.currentEditor() == nil ? 0 : turns + 1
            if turns == 0 { window.makeFirstResponder(field) }
            return turns == 10
        }
        try #require(field.currentEditor() as? NSTextView).insertNewline(nil)
        #expect(reported.forms.contains(.save))
        try await until("the locked field") { field.currentEditor() == nil }
        reported.form.rejected(
            AddressErrors(
                street: "Diese Straße gibt es in Köln nicht.",
                city: nil,
                form: nil
            )
        )
        try await until("the focus in the field") { field.currentEditor() != nil }
        window.close()
    }

    @Test func theFocusGoesToTheTitleWhenTheOrderIsCancelled() async throws {
        let shown = Shown()
        var actions: [OrdersPageAction] = []
        let window = window(Orders(shown: shown) { actions.append($0) })
        let title = try await title(of: window)
        try await until("the question") { alertButton("Stornieren", in: window) != nil }
        #expect(alertButton("Abbrechen", in: window) != nil)
        alertButton("Stornieren", in: window)?.performClick(nil)
        try await until("the answer") { actions.contains(.closeQuestion) }
        #expect(actions == [.confirmCancel(OrderRowExample.open.content.id), .closeQuestion])
        shown.orders = OrdersPageExample.filled.content
        try await until("the closed question") { window.attachedSheet == nil }
        window.makeFirstResponder(nil)
        #expect(focus(in: window) == nil)
        // An answer without the order: its button is gone.
        shown.orders = OrdersPageExample.empty.content
        try await until("the focus on the title") { focus(in: window) == title }
        window.close()
    }

    @Test func theFocusStaysWhenAButtonVanishesThatNobodyPressed() async throws {
        let shown = Shown()
        shown.orders = OrdersPageExample.filled.content
        let window = window(Orders(shown: shown) { _ in })
        _ = try await title(of: window)
        window.makeFirstResponder(nil)
        shown.orders = OrdersPageExample.empty.content
        // The new page is drawn once the view takes less room for its rows.
        try await until("the empty page") {
            window.layoutIfNeeded()
            return descendants(window.contentView ?? NSView()).allSatisfy { !($0 is NSScrollView) }
        }
        #expect(focus(in: window) == nil)
        window.close()
    }

    @Test func theFocusGoesToTheTitleWhenTheFilterIsReset() async throws {
        let shown = Shown()
        shown.orders = OrdersPageExample.noMatch.content
        var actions: [OrdersPageAction] = []
        let window = window(Orders(shown: shown) { actions.append($0) })
        let title = try await title(of: window)
        try press(in: window) { actions.contains(.resetFilter) }
        window.makeFirstResponder(nil)
        shown.orders = OrdersPageExample.filled.content
        try await until("the focus on the title") { focus(in: window) == title }
        window.close()
    }

    @Test func theFocusGoesToTheTitleWhenTheOrderIsClosed() async throws {
        let shown = Shown()
        shown.orders = filled(isCovered: true)
        let window = window(Orders(shown: shown) { _ in })
        let title = try await title(of: window)
        window.makeFirstResponder(nil)
        shown.orders = filled(isCovered: false)
        try await until("the focus on the title") { focus(in: window) == title }
        window.close()
    }

    @Test func theFocusGoesToTheTitleWhenTheConflictIsDecided() async throws {
        let shown = Shown()
        var actions: [AddressPageAction] = []
        let window = window(AddressSheet(shown: shown) { actions.append($0) })
        let title = try await title(of: window)
        let taken = AddressPageAction.form(.takeCurrent)
        try press(in: window) { actions.contains(taken) }
        window.makeFirstResponder(nil)
        shown.address = AddressPageExample.form.content
        try await until("the focus on the title") { focus(in: window) == title }
        window.close()
    }
}
#endif
