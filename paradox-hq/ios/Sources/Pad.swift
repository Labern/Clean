import SwiftUI
import SwiftData

// What the iPad has that the phone doesn't: columns that fill whatever width the window has,
// the menu bar and its keyboard shortcuts, windows of their own for a note or a project,
// and a panel for one line or payment. None of it is reached at the phone's width.
// There is no column of sections and no list down the left (Londaro, 2026-12-15: "A column on the
// left? Really?"): `Stage.swift` has the bar along the top, and every section is the whole screen.

// MARK: - Columns

/// Which column each card goes in: in order, each to the column that is shortest so far.
nonisolated enum Columns {
    /// The narrowest a column of cards may be before one fewer is used.
    static let narrowest: CGFloat = 340
    static let most = 4

    static func count(width: CGFloat, spacing: CGFloat, narrowest: CGFloat = narrowest) -> Int {
        guard width.isFinite, width > 0 else { return 1 }
        return min(most, max(1, Int((width + spacing) / (narrowest + spacing))))
    }

    /// How far down each card starts, and how tall the page comes out.
    static func tops(_ heights: [CGFloat], _ places: [Int], spans: [Int] = [], in count: Int, spacing: CGFloat) -> (tops: [CGFloat], height: CGFloat) {
        var tall = [CGFloat](repeating: 0, count: max(1, count))
        var tops: [CGFloat] = []
        for (index, height) in heights.enumerated() {
            let columns = places[index]..<min(tall.count, places[index] + span(spans, index, count))
            let top = tall[columns].max() ?? 0
            tops.append(top)
            // An empty card takes no room, so it doesn't move what follows it.
            if height > 0 { for column in columns { tall[column] = top + height + spacing } }
        }
        return (tops, max(0, (tall.max() ?? 0) - spacing))
    }

    private static func span(_ spans: [Int], _ index: Int, _ count: Int) -> Int {
        min(max(1, count), max(1, index < spans.count ? spans[index] : 1))
    }

    static func place(_ heights: [CGFloat], spans: [Int] = [], in count: Int, spacing: CGFloat) -> [Int] {
        var tall = [CGFloat](repeating: 0, count: max(1, count))
        return heights.enumerated().map { index, height in
            let wide = span(spans, index, count)
            // Where it would start highest; the leftmost of equals.
            let starts = (0...(tall.count - wide)).map { (column: $0, top: tall[$0..<($0 + wide)].max() ?? 0) }
            let best = starts.min { $0.top < $1.top } ?? (0, 0)
            if height > 0 { for column in best.column..<(best.column + wide) { tall[column] = best.top + height + spacing } }
            return best.column
        }
    }

    /// The tallest column.
    static func height(_ heights: [CGFloat], _ places: [Int], spans: [Int] = [], in count: Int, spacing: CGFloat) -> CGFloat {
        tops(heights, places, spans: spans, in: count, spacing: spacing).height
    }

    /// Cards stay in their columns while they grow and fold; they are dealt again only when that
    /// would make the page a good deal shorter, so ticking a line never sends a card across the screen.
    static func settle(_ heights: [CGFloat], kept: [Int], spans: [Int] = [], in count: Int, spacing: CGFloat) -> [Int] {
        let fresh = place(heights, spans: spans, in: count, spacing: spacing)
        guard kept.count == heights.count, kept.indices.allSatisfy({ kept[$0] + span(spans, $0, count) <= count }) else { return fresh }
        let now = height(heights, kept, spans: spans, in: count, spacing: spacing)
        let best = height(heights, fresh, spans: spans, in: count, spacing: spacing)
        return now > best * 1.3 ? fresh : kept
    }
}

/// How many columns a card takes, where there are that many.
private nonisolated struct CardSpan: LayoutValueKey { static let defaultValue = 1 }

/// Cards in as many columns as fit the window, from one to four.
struct CardColumns: SwiftUI.Layout {
    var spacing: CGFloat = 18
    var rowSpacing: CGFloat = 22
    var narrowest: CGFloat = Columns.narrowest

    struct Cache {
        var places: [Int] = []
        var count = 0
    }

    func makeCache(subviews: Subviews) -> Cache { Cache() }

    func updateCache(_ cache: inout Cache, subviews: Subviews) {
        if cache.places.count != subviews.count { cache.places = [] }
    }

    private func arrange(_ width: CGFloat, _ subviews: Subviews, _ cache: inout Cache) -> (column: CGFloat, widths: [CGFloat], heights: [CGFloat], spans: [Int]) {
        let count = Columns.count(width: width, spacing: spacing, narrowest: narrowest)
        let column = max(0, (width - spacing * CGFloat(count - 1)) / CGFloat(count))
        let spans = subviews.map { min(count, max(1, $0[CardSpan.self])) }
        let widths = spans.map { column * CGFloat($0) + spacing * CGFloat($0 - 1) }
        let heights = zip(subviews, widths).map { $0.sizeThatFits(ProposedViewSize(width: $1, height: nil)).height }
        cache.places = Columns.settle(heights, kept: cache.count == count ? cache.places : [], spans: spans, in: count, spacing: rowSpacing)
        cache.count = count
        return (column, widths, heights, spans)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) -> CGSize {
        let width = proposal.width.flatMap { $0.isFinite ? $0 : nil } ?? Wide.column
        let (_, _, heights, spans) = arrange(width, subviews, &cache)
        return CGSize(width: width, height: Columns.height(heights, cache.places, spans: spans, in: cache.count, spacing: rowSpacing))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout Cache) {
        let (column, widths, heights, spans) = arrange(bounds.width, subviews, &cache)
        let tops = Columns.tops(heights, cache.places, spans: spans, in: cache.count, spacing: rowSpacing).tops
        for (index, subview) in subviews.enumerated() {
            subview.place(at: CGPoint(x: bounds.minX + CGFloat(cache.places[index]) * (column + spacing), y: bounds.minY + tops[index]),
                          anchor: .topLeading, proposal: ProposedViewSize(width: widths[index], height: heights[index]))
        }
    }
}

/// Cards in columns where the window has room, one under another on a phone.
struct CardFlow<Content: View>: View {
    var spacing: CGFloat = 22
    @ViewBuilder var content: () -> Content
    @Environment(\.horizontalSizeClass) private var size

    var body: some View {
        if size == .regular {
            CardColumns { content() }
        } else {
            VStack(alignment: .leading, spacing: spacing, content: content)
        }
    }
}

extension View {
    /// A card this many columns wide.
    func span(_ columns: Int) -> some View { layoutValue(key: CardSpan.self, value: columns) }

    /// The pointer lifts what it is over, as it does in Apple's own apps.
    func pointer(_ radius: CGFloat = 16) -> some View {
        contentShape(.hoverEffect, RoundedRectangle(cornerRadius: radius, style: .continuous))
            .hoverEffect(.highlight)
    }
}

// MARK: - One window's state

/// What a window is showing, and what the menu bar has just asked it for. Each window has its own.
@MainActor @Observable final class Deck {
    var screen: Screen
    /// A note to open, made from the menu bar.
    var note: Note? = nil
    /// Waiting to be taken by the page on show: put the cursor in the search field, or in the add bar.
    var finding = false
    var adding = false
    var newProject = false
    /// Goes up each time Refresh is chosen.
    var refreshes = 0
    /// A refresh is under way, and how many have finished: the stars in the bar along the top turn, then play.
    var working = false
    var refreshed = 0

    init(_ screen: Screen) { self.screen = screen }

    /// Searches where there is something to search: the page on show, else Notes.
    func find() {
        if screen != .notes, screen != .centre { screen = .notes }
        finding = true
    }

    func addToDo() {
        screen = .projects
        adding = true
    }

    func addProject() {
        screen = .board
        newProject = true
    }

    func write(in context: ModelContext) {
        let made = Note()
        context.insert(made)
        screen = .notes
        note = made
    }
}

/// The menu bar on iPad, and the shortcuts shown when ⌘ is held.
struct DeckCommands: Commands {
    @FocusedValue(Deck.self) private var deck
    let container: ModelContainer

    static let places: [(name: String, symbol: String, screen: Screen, key: KeyEquivalent)] = [
        ("Work", "star.fill", .today, "1"), ("To-do", "checklist", .projects, "2"),
        ("Projects", "square.stack.3d.up.fill", .board, "3"), ("Notes", "note.text", .notes, "4"),
        ("Money", "chart.bar.fill", .money, "5"), ("Company", "building.columns.fill", .company, "6"),
        ("Command centre", "square.grid.2x2.fill", .centre, "7"),
        ("Agents", "bubble.left.and.bubble.right.fill", .agents, "8"),
    ]

    var body: some Commands {
        CommandGroup(before: .newItem) {
            Button("New Note", systemImage: "square.and.pencil") { deck?.write(in: container.mainContext) }
                .keyboardShortcut("n")
                .disabled(deck == nil)
            Button("New To-do", systemImage: "checklist") { deck?.addToDo() }
                .keyboardShortcut("t")
                .disabled(deck == nil)
            Button("New Project", systemImage: "square.stack.3d.up") { deck?.addProject() }
                .keyboardShortcut("p", modifiers: [.command, .shift])
                .disabled(deck == nil)
        }
        CommandGroup(after: .textEditing) {
            Button("Find", systemImage: "magnifyingglass") { deck?.find() }
                .keyboardShortcut("f")
                .disabled(deck == nil)
        }
        CommandMenu("Go") {
            ForEach(Self.places, id: \.screen) { place in
                Button(place.name) { deck?.screen = place.screen }
                    .keyboardShortcut(place.key)
                    .disabled(deck == nil)
            }
            Divider()
            Button("Refresh", systemImage: "arrow.clockwise") { deck?.refreshes += 1 }
                .keyboardShortcut("r")
                .disabled(deck == nil)
        }
    }
}

// MARK: - Beside the page

/// The payment or customer open beside Money on iPad. Absent where they open as pages.
@MainActor @Observable final class MoneyPane {
    enum Pick: Hashable {
        case payment(Payment), customer(Customer), customers([Customer])
    }
    var pick: Pick? = nil
}

/// A row that opens a payment or a customer: beside Money on iPad, as a page on the phone.
struct MoneyLink<Label: View>: View {
    @Environment(MoneyPane.self) private var pane: MoneyPane?
    let pick: MoneyPane.Pick
    @ViewBuilder var label: () -> Label

    var body: some View {
        if let pane {
            Button {
                pane.pick = pane.pick == pick ? nil : pick
            } label: {
                label().background(pane.pick == pick ? Ink.surface2 : .clear)
            }
            .buttonStyle(.plain)
            .pointer(12)
            .accessibilityAddTraits(pane.pick == pick ? .isSelected : [])
        } else {
            NavigationLink(value: pick, label: label)
                .buttonStyle(.plain)
        }
    }
}

struct MoneyPage: View {
    let pick: MoneyPane.Pick

    var body: some View {
        switch pick {
        case .payment(let payment): PaymentDetail(payment: payment)
        case .customer(let customer): CustomerDetail(customer: customer)
        case .customers(let customers): CustomerList(customers: customers)
        }
    }
}

// MARK: - Windows of their own

/// A note or a project in a window of its own.
nonisolated enum Loose: Codable, Hashable, Sendable {
    case note(PersistentIdentifier), project(PersistentIdentifier)
}

struct LooseWindow: View {
    let loose: Loose
    @Query private var notes: [Note]
    @Query private var projects: [Project]
    @Environment(\.dismissWindow) private var dismissWindow

    var body: some View {
        NavigationStack {
            Group {
                switch loose {
                case .note(let id):
                    if let note = notes.first(where: { $0.persistentModelID == id }) {
                        NoteEditor(note: note)
                    } else {
                        gone("This note has been deleted.")
                    }
                case .project(let id):
                    if let project = projects.first(where: { $0.persistentModelID == id }) {
                        ProjectDetail(project: project)
                            .navigationDestination(for: Note.self) { NoteEditor(note: $0).environment(\.leave, nil) }
                    } else {
                        gone("This project has been deleted.")
                    }
                }
            }
            .environment(\.leave, Leave { dismissWindow() })
        }
    }

    private func gone(_ words: String) -> some View {
        Text(words)
            .foregroundStyle(Ink.muted)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Ink.ground)
    }
}

/// "Open in New Window", for a menu. Nothing where there is only ever one window.
struct ApartButton<Model: PersistentModel>: View {
    let model: Model
    let loose: (PersistentIdentifier) -> Loose
    @Environment(\.supportsMultipleWindows) private var several
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        if several {
            Button("Open in New Window", systemImage: "macwindow.badge.plus") {
                // One made this moment has only a passing name until it is saved.
                try? model.modelContext?.save()
                openWindow(value: loose(model.persistentModelID))
            }
        }
    }
}

/// What holding a note or a project offers on iPad. The phone has no second window, so there it adds nothing.
private struct Apart<Model: PersistentModel>: ViewModifier {
    let model: Model
    let loose: (PersistentIdentifier) -> Loose
    @Environment(\.supportsMultipleWindows) private var several

    func body(content: Content) -> some View {
        if several {
            content.contextMenu { ApartButton(model: model, loose: loose) }
        } else {
            content
        }
    }
}

extension View {
    func apart(_ note: Note) -> some View { modifier(Apart(model: note) { .note($0) }) }
    func apart(_ project: Project) -> some View { modifier(Apart(model: project) { .project($0) }) }
}

extension PersistentModel {
    /// Deleted, whether or not that has been saved yet.
    var isGone: Bool { isDeleted || modelContext == nil }
}

@MainActor enum Windows {
    /// Another window is still in front, so the app as a whole hasn't been left.
    static var anyInFront: Bool {
        UIApplication.shared.connectedScenes.contains {
            $0 is UIWindowScene && ($0.activationState == .foregroundActive || $0.activationState == .foregroundInactive)
        }
    }
}
