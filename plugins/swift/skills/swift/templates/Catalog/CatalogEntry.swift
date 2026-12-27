import SwiftUI

// One component or page with every example of it. The names come from the examples' enum, so none can be missing here.
struct CatalogEntry: Identifiable {
    let name: String
    let states: [String]
    // Draws one state; the second argument receives every action the view reports.
    let render: @MainActor (String, @escaping (String) -> Void) -> AnyView

    var id: String { name }

    init<Example: CaseIterable & RawRepresentable<String>, Drawn: View>(
        _ name: String,
        _ examples: Example.Type,
        @ViewBuilder draw: @escaping @MainActor (Example, @escaping (String) -> Void) -> Drawn
    ) {
        self.name = name
        states = examples.allCases.map(\.rawValue)
        render = { state, log in
            AnyView(Example(rawValue: state).map { draw($0, log) })
        }
    }
}
