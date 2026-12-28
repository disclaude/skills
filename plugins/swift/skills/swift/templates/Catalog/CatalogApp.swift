import SwiftUI

@main
struct CatalogApp: App {
    init() {
        // -list YES names every picture on the console, so that the script for the shots cannot miss one.
        guard UserDefaults.standard.bool(forKey: "list") else { return }
        for entry in registry {
            for state in entry.states { print("picture \(entry.name) \(state)") }
        }
        exit(0)
    }

    var body: some Scene {
        WindowGroup {
            Catalog(launch: .fromArguments())
        }
    }
}

enum Appearance: String, CaseIterable {
    case system, light, dark

    var scheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

enum StageWidth: String, CaseIterable {
    case narrow, phone, desktop, fill

    var points: CGFloat? {
        switch self {
        case .narrow: 320
        case .phone: 390
        case .desktop: 1280
        case .fill: nil
        }
    }
}

// Launch arguments open one picture directly: -component OrderRow -state cancelled -appearance dark -width phone
struct Launch {
    let story: String?
    let appearance: Appearance
    let width: StageWidth

    @MainActor static func fromArguments(_ defaults: UserDefaults = .standard) -> Launch {
        let entry = registry.first { $0.name == defaults.string(forKey: "component") }
        let state = entry.flatMap { entry in
            entry.states.first { $0 == defaults.string(forKey: "state") } ?? entry.states.first
        }
        return Launch(
            story: entry.flatMap { entry in state.map { "\(entry.name)/\($0)" } },
            appearance: defaults.string(forKey: "appearance").flatMap(Appearance.init(rawValue:)) ?? .system,
            width: defaults.string(forKey: "width").flatMap(StageWidth.init(rawValue:)) ?? .fill
        )
    }
}

struct Catalog: View {
    // No default values: Xcode 27 lets one win silently over what init sets.
    @State private var selection: String?
    @State private var appearance: Appearance
    @State private var width: StageWidth
    @State private var column: NavigationSplitViewColumn
    @State private var visibility: NavigationSplitViewVisibility
    @State private var actions: [String]
    @Environment(\.colorScheme) private var catalogScheme

    init(launch: Launch) {
        _selection = State(initialValue: launch.story)
        _appearance = State(initialValue: launch.appearance)
        _width = State(initialValue: launch.width)
        _column = State(initialValue: launch.story == nil ? .sidebar : .detail)
        // A launch into a picture gives the stage the whole window.
        _visibility = State(initialValue: launch.story == nil ? .automatic : .detailOnly)
        _actions = State(initialValue: [])
    }

    var body: some View {
        NavigationSplitView(columnVisibility: $visibility, preferredCompactColumn: $column) {
            List(selection: $selection) {
                ForEach(registry) { entry in
                    Section(entry.name) {
                        ForEach(entry.states, id: \.self) { state in
                            Text(state).tag("\(entry.name)/\(state)")
                        }
                    }
                }
            }
            .navigationTitle("Catalog")
        } detail: {
            if let story = selection.flatMap(story(for:)) {
                stage(story.entry, story.state)
                    .toolbar { controls }
                    .safeAreaInset(edge: .bottom) { actionLog }
            } else {
                ContentUnavailableView("No picture selected", systemImage: "square.stack.3d.up")
            }
        }
    }

    private func story(for id: String) -> (entry: CatalogEntry, state: String)? {
        let parts = id.split(separator: "/", maxSplits: 1).map(String.init)
        guard parts.count == 2, let entry = registry.first(where: { $0.name == parts[0] }) else { return nil }
        return (entry, parts[1])
    }

    // The appearance applies to the stage only, so the catalog around it stays readable.
    private func stage(_ entry: CatalogEntry, _ state: String) -> some View {
        ScrollView(width.points == nil ? .vertical : [.horizontal, .vertical]) {
            entry.render(state) { log("\(entry.name)/\(state): \($0)") }
                .frame(width: width.points, alignment: .topLeading)
                .background(.background)
                .environment(\.colorScheme, appearance.scheme ?? catalogScheme)
        }
    }

    @ToolbarContentBuilder private var controls: some ToolbarContent {
        ToolbarItemGroup {
            Picker("Appearance", selection: $appearance) {
                ForEach(Appearance.allCases, id: \.self) { Text($0.rawValue) }
            }
            Picker("Width", selection: $width) {
                ForEach(StageWidth.allCases, id: \.self) { Text($0.rawValue) }
            }
        }
    }

    private var actionLog: some View {
        VStack(alignment: .leading) {
            ForEach(Array(actions.enumerated()), id: \.offset) { _, line in
                Text(line).lineLimit(1)
            }
        }
        .monospaced()
    }

    private func log(_ action: String) {
        actions = Array((actions + [action]).suffix(5))
    }
}
