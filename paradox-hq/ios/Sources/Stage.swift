import SwiftUI
import SwiftData

// The iPad's whole screen: the mark, the sections and the account in one slim bar along the top,
// and beneath it the section, edge to edge. What is tapped grows out of its card to fill the screen.

/// The sections of a window with room. Each keeps its place while another is on show.
struct Stage: View {
    @Bindable var deck: Deck
    @State private var visited: Set<Screen> = []
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            StageBar(deck: deck)
            ZStack {
                ForEach(DeckCommands.places.map(\.screen), id: \.self) { screen in
                    if screen == deck.screen || visited.contains(screen) {
                        let on = screen == deck.screen
                        page(screen)
                            .opacity(on ? 1 : 0)
                            .scaleEffect(on || reduceMotion ? 1 : 0.985)
                            .allowsHitTesting(on)
                            .accessibilityHidden(!on)
                            .zIndex(on ? 1 : 0)
                    }
                }
            }
            .animation(reduceMotion ? nil : .snappy(duration: 0.26), value: deck.screen)
        }
        .background(Ink.ground.ignoresSafeArea())
        .onChange(of: deck.screen, initial: true) { _, new in visited.insert(new) }
    }

    @ViewBuilder
    private func page(_ screen: Screen) -> some View {
        switch screen {
        case .today: TodayView()
        case .projects: ProjectsView(fixed: .todo)
        case .board: ProjectsView(fixed: .projects)
        case .notes: NotesView()
        case .money: MoneyView()
        case .company: CompanyView()
        case .centre: CommandCentre()
        case .agents: AgentsView(heading: true)
        }
    }
}

/// The mark on the left, the sections in the middle of the screen, the account on the right.
struct StageBar: View {
    @Bindable var deck: Deck
    @Environment(MoneyStore.self) private var money
    @State private var taps = 0
    @State private var width: CGFloat = 1366

    private var roomy: Bool { width > 1250 }

    var body: some View {
        // What each side may take, so the sections stay on the screen's own centre line.
        let side: CGFloat = roomy ? 210 : 118
        ZStack {
            HStack(spacing: 12) {
                MarkView(width: roomy ? 118 : 98, twinkle: taps + deck.refreshed)
                    .hunt(taps)
                    .contentShape(Rectangle())
                    .onTapGesture { taps += 1 }
                    .accessibilityAddTraits(.isButton)
                if deck.working || money.loading { StarSpinner(size: 22) }
                Spacer(minLength: 0)
                ProfileBadge(compact: !roomy)
                    .fixedSize()
            }
            // Clear of the window's own buttons when the app is in a window.
            .containerCornerOffset(.leading, sizeToFit: true)
            ViewThatFits(in: .horizontal) {
                sections(icons: true, words: true)
                sections(icons: false, words: true)
                sections(icons: true, words: false)
            }
            .frame(maxWidth: max(200, width - side * 2))
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 14)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
    }

    private func sections(icons: Bool, words: Bool) -> some View {
        HStack(spacing: 2) {
            ForEach(DeckCommands.places, id: \.screen) { place in
                StageTab(name: place.name, symbol: place.symbol, on: deck.screen == place.screen,
                         icon: icons, word: words || deck.screen == place.screen) { deck.screen = place.screen }
            }
        }
        .padding(4)
        .background(Ink.surface, in: Capsule())
        .overlay { Capsule().strokeBorder(Ink.edge, lineWidth: 1) }
        .sensoryFeedback(.impact(weight: .medium), trigger: deck.screen)
    }
}

/// One section in the bar. The one on show is lit: its symbol in the accent, with the light it throws on the black.
private struct StageTab: View {
    let name: String
    let symbol: String
    let on: Bool
    let icon: Bool
    let word: Bool
    let go: () -> Void
    @State private var hits = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Button {
            guard !on else { return }
            if !reduceMotion { hits += 1 }
            go()
        } label: {
            HStack(spacing: 7) {
                if icon {
                    Image(systemName: symbol)
                        .font(Face.at(14, .semibold))
                        .foregroundStyle(on ? Ink.violet : Ink.muted)
                        .shadow(color: on && scheme == .dark ? Ink.violet.opacity(0.9) : .clear, radius: 9)
                }
                if word {
                    Text(name)
                        .font(Face.at(15, .medium))
                        .foregroundStyle(on ? Ink.head : Ink.muted)
                        .lineLimit(1)
                        .fixedSize()
                }
            }
            .padding(.horizontal, icon && word ? 13 : 12)
            .frame(minHeight: 40)
            .background(on ? Ink.surface2 : .clear, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .contentShape(.hoverEffect, Capsule())
        .hoverEffect(.highlight)
        // Hit stop: it swells, holds for a few frames, and settles.
        .keyframeAnimator(initialValue: CGFloat(1), trigger: hits) { view, scale in
            view.scaleEffect(scale)
        } keyframes: { _ in
            KeyframeTrack {
                LinearKeyframe(1.07, duration: 0.05)
                LinearKeyframe(1.07, duration: 0.08)
                SpringKeyframe(1.0, duration: 0.3, spring: .bouncy)
            }
        }
        .accessibilityLabel(name)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// ——— Dashboard ———
struct DashboardRule: View {
    var body: some View {
        // In grey: the white version shouted over the mark (Labern, 2026-11-18: "it looks worse. Try a grey variation.").
        HStack(spacing: 12) {
            Rectangle().fill(Ink.idle).frame(height: 1)
            Text("Dashboard")
                .font(Face.graphik(15))
                .tracking(0.6)
                .foregroundStyle(Ink.muted)
                .lineLimit(1)
                .fixedSize()
            Rectangle().fill(Ink.idle).frame(height: 1)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Dashboard")
        .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - To-do, the whole screen

/// Every list at once: yours and each project's, each a card that can be added to, ticked and reordered.
/// A line opens in a panel; a list's name opens it as a page.
struct TodoBoard: View {
    let projects: [Project]
    @State private var path = NavigationPath()
    @State private var item: FocusItem? = nil
    @Namespace private var space

    var body: some View {
        let lists = projects.filter(\.isPersonal) + projects.filter { !$0.isPersonal }
        let open = lists.reduce(0) { $0 + $1.tally.total - $1.tally.done }
        NavigationStack(path: $path) {
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        Heading(title: "To-do", detail: open == 0 ? "All done" : "\(open) open")
                        CardColumns {
                            ForEach(Array(lists.enumerated()), id: \.element.persistentModelID) { index, list in
                                MyListCard(project: list, open: { item = $0 }, openAll: { path.append(list) }) {
                                    withAnimation(.snappy) { proxy.scrollTo(MyListCard.field(list), anchor: .bottom) }
                                }
                                .matchedTransitionSource(id: list.persistentModelID, in: space)
                                .rise(index)
                            }
                        }
                    }
                    .page(width: Wide.full)
                }
                .scrollIndicators(.hidden)
                .scrollDismissesKeyboard(.interactively)
                .statusBarFade()
                .background(Ink.ground)
                .toolbar(.hidden, for: .navigationBar)
            }
            .navigationDestination(for: Project.self) { list in
                ProjectDetail(project: list).navigationTransition(.zoom(sourceID: list.persistentModelID, in: space))
            }
            .navigationDestination(for: Note.self) { NoteEditor(note: $0) }
        }
        .linePanel($item)
    }
}

extension View {
    /// One to-do line in a panel over the page.
    func linePanel(_ item: Binding<FocusItem?>) -> some View {
        sheet(item: item) { line in
            NavigationStack {
                ItemPage(item: line, tint: Ink.tint(line.owner?.tint ?? 0xFFFFFF))
                    .environment(\.leave, Leave { item.wrappedValue = nil })
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Close", systemImage: "xmark") { item.wrappedValue = nil }
                                .keyboardShortcut(.cancelAction)
                        }
                    }
            }
            .presentationSizing(.form)
        }
    }
}

// MARK: - Projects, the whole screen

struct ProjectBoard: View {
    let projects: [Project]
    @Binding var adding: Bool
    @Environment(FeedSync.self) private var feed
    @Environment(\.modelContext) private var context
    @State private var path = NavigationPath()
    @State private var over: PersistentIdentifier? = nil
    @Namespace private var space

    var body: some View {
        let shown = projects.filter { !$0.isPersonal }
        let open = shown.reduce(0) { $0 + $1.tally.total - $1.tally.done }
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    Heading(title: "Projects", detail: shown.isEmpty ? "" : open == 0 ? "All done" : "\(open) open")
                    CardColumns(rowSpacing: 18) {
                        ForEach(Array(shown.enumerated()), id: \.element.persistentModelID) { index, project in
                            Button { path.append(project) } label: {
                                ProjectCard(project: project, lines: 5)
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 16, style: .continuous)
                                            .strokeBorder(Ink.head, lineWidth: over == project.persistentModelID ? 2 : 0)
                                    }
                            }
                            .buttonStyle(.plain)
                            .pointer()
                            .matchedTransitionSource(id: project.persistentModelID, in: space)
                            .apart(project)
                            // Held and dropped on another, it takes that one's place.
                            .draggable(Self.tag(project))
                            .dropDestination(for: String.self) { dropped, _ in
                                over = nil
                                return move(dropped.first, onto: index, in: shown)
                            } isTargeted: { inside in
                                if inside { over = project.persistentModelID } else if over == project.persistentModelID { over = nil }
                            }
                            .rise(index)
                        }
                        Button { adding = true } label: { Label("New project", systemImage: "plus") }
                            .buttonStyle(QuietButtonStyle())
                    }
                    if feed.isSet, !feed.status.isEmpty {
                        Text("Claude: \(feed.status)")
                            .font(Face.style(.footnote))
                            .foregroundStyle(feed.failed ? Ink.hazard : Ink.muted)
                    }
                }
                .page(width: Wide.full)
            }
            .scrollIndicators(.hidden)
            .statusBarFade()
            .background(Ink.ground)
            .toolbar(.hidden, for: .navigationBar)
            .refreshStars { await feed.pull(into: context) }
            .navigationDestination(for: Project.self) { project in
                ProjectDetail(project: project).navigationTransition(.zoom(sourceID: project.persistentModelID, in: space))
            }
            .navigationDestination(for: Note.self) { NoteEditor(note: $0) }
        }
        .sheet(isPresented: $adding) { ProjectEditor(project: nil) }
        .onAppear {
            if Launch.screen == "board-project", path.isEmpty, let first = shown.first { path.append(first) }
        }
    }

    private static func tag(_ project: Project) -> String { "project:\(project.persistentModelID.hashValue)" }

    private func move(_ payload: String?, onto target: Int, in shown: [Project]) -> Bool {
        guard let from = shown.firstIndex(where: { Self.tag($0) == payload }), from != target else { return false }
        var row = shown
        row.insert(row.remove(at: from), at: target)
        withAnimation(.snappy) {
            // "My list" keeps its place ahead of them all (its order is below zero).
            for (index, project) in row.enumerated() where project.order != index { project.order = index }
        }
        Thud.play()
        return true
    }
}

// MARK: - Notes, the whole screen

/// A note on the wall: its title and as much of it as fits, the day, and its section in its colour.
struct NoteTile: View {
    @Bindable var note: Note
    let open: () -> Void
    @Environment(\.modelContext) private var context

    var body: some View {
        let words = NoteText.preview(note.text)
        Button(action: open) {
            Card(padding: 18) {
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        if note.done {
                            Image(systemName: "checkmark.circle.fill").foregroundStyle(Ink.ok)
                        }
                        Text(NoteText.title(note.text))
                            .font(Face.style(.title3, .semibold))
                            .strikethrough(note.done)
                            .foregroundStyle(note.done ? Ink.muted : Ink.head)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                        Spacer(minLength: 0)
                        if note.pinned {
                            Image(systemName: "pin.fill")
                                .font(Face.style(.caption))
                                .foregroundStyle(Ink.violet)
                        }
                    }
                    if !words.isEmpty, !note.done {
                        Text(words)
                            .font(Face.style(.subheadline))
                            .lineSpacing(3)
                            .foregroundStyle(Ink.body)
                            .lineLimit(9)
                            .multilineTextAlignment(.leading)
                    }
                    HStack(spacing: 8) {
                        Text(note.edited, format: NoteRow.stamp(note.edited)).foregroundStyle(Ink.muted)
                        if let project = note.project {
                            Text(project.name).foregroundStyle(Ink.tint(project.tint)).lineLimit(1)
                        }
                    }
                    .font(Face.style(.footnote))
                    .padding(.top, 2)
                }
            }
        }
        .buttonStyle(.plain)
        .pointer()
        .contextMenu {
            Button(note.done ? "Not done" : "Done", systemImage: note.done ? "arrow.uturn.backward" : "checkmark") {
                let finishing = !note.done
                if finishing { Thud.success() } else { Thud.play() }
                withAnimation(.snappy) { note.set(done: finishing) }
            }
            Button(note.pinned ? "Unpin" : "Pin", systemImage: note.pinned ? "pin.slash" : "pin") {
                withAnimation(.snappy) { note.pinned.toggle() }
            }
            ApartButton(model: note) { .note($0) }
            Divider()
            Button("Delete", systemImage: "trash", role: .destructive) {
                withAnimation {
                    context.delete(note)
                    try? context.save()
                }
            }
        }
    }
}

extension NoteText {
    /// What follows the title, with its line breaks.
    static func preview(_ text: String) -> String {
        text.split(whereSeparator: \.isNewline).map { NoteMarkup.plain(String($0)) }
            .filter { !$0.isEmpty }.dropFirst().prefix(12).joined(separator: "\n")
    }
}
