import SwiftUI

/// Pills that wrap onto the next line.
struct Flow: SwiftUI.Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        place(subviews, width: proposal.width ?? .infinity).size
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let placed = place(subviews, width: bounds.width)
        for (view, frame) in zip(subviews, placed.frames) {
            view.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: ProposedViewSize(frame.size))
        }
    }

    private func place(_ subviews: Subviews, width: CGFloat) -> (frames: [CGRect], size: CGSize) {
        var frames: [CGRect] = []
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0, widest: CGFloat = 0
        for view in subviews {
            var size = view.sizeThatFits(.unspecified)
            size.width = min(size.width, width)
            if x > 0, x + size.width > width { x = 0; y += row + spacing; row = 0 }
            frames.append(CGRect(origin: CGPoint(x: x, y: y), size: size))
            x += size.width + spacing
            widest = max(widest, x - spacing)
            row = max(row, size.height)
        }
        return (frames, CGSize(width: widest, height: y + row))
    }
}

/// A project's facts: public or not, its version, its site, its repo, what it runs on.
struct FactPills: View {
    let facts: ProjectFacts
    /// The site is already shown beside this.
    var hidingSite = false
    @Environment(RegisterStore.self) private var register
    @Environment(\.openURL) private var openURL

    var body: some View {
        Flow {
            // "Not public yet" only when the store says so; the record alone can't tell.
            if facts.isPublic {
                Pill(text: "Public", color: Ink.ok)
            } else if facts.id != nil {
                Pill(text: "Not public yet")
            }
            if !facts.version.isEmpty {
                link(facts.version, facts.versionLink, Ink.violet)
            } else if register.versionProblem(facts.slug) != nil {
                Pill(text: "Version unread", color: Ink.hazard)
            }
            if !facts.site.isEmpty, !hidingSite { link(facts.siteTitle, facts.siteLink, Ink.body) }
            if !facts.repo.isEmpty { link(facts.repoTitle, facts.repoLink, Ink.body) }
            ForEach(facts.platforms, id: \.self) { Pill(text: ProjectFacts.platformNames[$0] ?? $0) }
        }
    }

    @ViewBuilder
    private func link(_ text: String, _ url: URL?, _ color: Color) -> some View {
        if let url {
            Button { openURL(url) } label: { Pill(text: "\(text) ↗", color: color) }
                .buttonStyle(.plain)
        } else {
            Pill(text: text, color: color)
        }
    }
}

/// One Claude session: what it is, what it needs or did. A tap opens it in Claude.
struct ClaudeRow: View {
    let session: ClaudeThread
    /// On the Work tab every one is waiting, so the time is shown instead of the state.
    var timed = false

    var body: some View {
        Button { if let link = session.link { ClaudeApp.open(link) } } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(session.title ?? "Claude")
                        .foregroundStyle(Ink.head)
                        .lineLimit(1)
                    let detail = [session.needs, session.done].compactMap { $0 }.first { !$0.isEmpty } ?? ""
                    if !detail.isEmpty {
                        Text(detail)
                            .font(Face.style(.caption))
                            .foregroundStyle(Ink.muted)
                            .lineLimit(2)
                    }
                }
                .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                if timed {
                    if let when = session.when {
                        Text(when, format: .relative(presentation: .numeric, unitsStyle: .narrow))
                            .font(Face.style(.caption))
                            .foregroundStyle(Ink.muted)
                    }
                } else if let state = session.state, !state.isEmpty {
                    Pill(text: session.stateTitle,
                         color: session.waiting ? Ink.amber : state == "working" ? Ink.violet : Ink.muted)
                }
                Image(systemName: "arrow.up.forward")
                    .font(Face.style(.caption2, .bold))
                    .foregroundStyle(Ink.idle)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(session.link == nil)
    }
}

/// The Work tab's "Claude needs you": every session waiting on you. Hidden when there is none.
struct ClaudeCard: View {
    @Environment(RegisterStore.self) private var register
    @State private var all = false
    private let few = 5

    var body: some View {
        let waiting = register.waiting
        if !waiting.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                SectionHeader(title: "Claude needs you", trailing: "\(waiting.count)")
                Card(padding: 0) {
                    VStack(alignment: .leading, spacing: 0) {
                        ForEach(Array((all ? waiting : Array(waiting.prefix(few))).enumerated()), id: \.element.id) { index, session in
                            if index > 0 { Hairline() }
                            ClaudeRow(session: session, timed: true)
                        }
                        if waiting.count > few {
                            Hairline()
                            MoreButton(all: $all, count: waiting.count)
                        }
                    }
                }
                if let listed = register.listed {
                    Text("Sessions were listed \(listed.formatted(.relative(presentation: .named)))")
                        .font(Face.style(.caption2))
                        .foregroundStyle(Ink.idle)
                        .padding(.horizontal, 4)
                }
            }
        }
    }
}

/// "All 14" / "Show fewer", the last line of a card.
private struct MoreButton: View {
    @Binding var all: Bool
    let count: Int

    var body: some View {
        Button { withAnimation(.snappy) { all.toggle() } } label: {
            Text(all ? "Show fewer" : "All \(count)")
                .font(Face.style(.subheadline))
                .foregroundStyle(Ink.muted)
                .frame(maxWidth: .infinity, minHeight: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .sensoryFeedback(.selection, trigger: all)
    }
}

/// A list of ideas in a card, with a plus when the store keeps ideas.
struct IdeasList: View {
    let ideas: [Idea]
    /// The projects a new idea starts in.
    var starting: [String] = []
    /// Every status, or (Work tab) the open ones first with the rest behind "All".
    var brief = false
    /// What to say when there is none; nothing hides the whole list.
    var none: String? = nil
    @Environment(RegisterStore.self) private var register
    @Environment(RecordStore.self) private var record
    @State private var open: Idea? = nil
    @State private var all = false
    private let few = 6

    var body: some View {
        let live = ideas.filter(\.status.isOpen)
        let shown = brief && !all ? Array(live.prefix(few)) : ideas
        if !ideas.isEmpty || (none != nil && register.kept.open) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 4) {
                    SectionHeader(title: "Ideas", trailing: live.isEmpty ? "" : "\(live.count)")
                    if register.kept.open {
                        Button { open = Idea(projects: starting) } label: {
                            Image(systemName: "plus")
                                .font(Face.style(.footnote, .bold))
                                .foregroundStyle(Ink.body)
                                .frame(width: 44, height: 24)
                                .contentShape(Rectangle().inset(by: -10))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Add an idea")
                    }
                }
                Card(padding: 0) {
                    VStack(alignment: .leading, spacing: 0) {
                        if shown.isEmpty {
                            Text(ideas.isEmpty ? none ?? "" : "None open.")
                                .font(Face.style(.subheadline))
                                .foregroundStyle(Ink.muted)
                                .padding(14)
                        }
                        ForEach(Array(shown.enumerated()), id: \.element.id) { index, idea in
                            if index > 0 { Hairline() }
                            row(idea)
                        }
                        if brief, all || ideas.count > shown.count {
                            Hairline()
                            MoreButton(all: $all, count: ideas.count)
                        }
                    }
                }
            }
            .sheet(item: $open) { IdeaSheet(idea: $0) }
        }
    }

    private func row(_ idea: Idea) -> some View {
        Button { open = idea } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(idea.title.isEmpty ? "New idea" : idea.title)
                        .foregroundStyle(Ink.body)
                        .lineLimit(1)
                    let names = IdeaSheet.names(idea, register, record.projects)
                    if brief, !names.isEmpty {
                        Text(names.joined(separator: " · "))
                            .font(Face.style(.caption))
                            .foregroundStyle(Ink.muted)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 0)
                if idea.status != .new {
                    Pill(text: idea.status.title, color: idea.status.colour)
                }
                Image(systemName: "chevron.right")
                    .font(Face.style(.caption, .semibold))
                    .foregroundStyle(Ink.idle)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 11)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

extension IdeaStatus {
    var colour: Color {
        switch self {
        case .doing: Ink.violet
        case .next, .shipped: Ink.ok
        case .new, .dropped: Ink.muted
        }
    }
}

/// One idea. Read only until the store keeps ideas.
struct IdeaSheet: View {
    @State var idea: Idea
    @Environment(RegisterStore.self) private var register
    @Environment(RecordStore.self) private var record
    @Environment(CloudSync.self) private var cloud
    @Environment(\.dismiss) private var dismiss
    @State private var deleting = false

    static func names(_ idea: Idea, _ register: RegisterStore, _ record: [RecordProject]) -> [String] {
        idea.projects.compactMap { key in
            register.kept.facts.first { $0.id == key || $0.slug == key }?.name ?? record.first { $0.id == key }?.name
        }
    }

    var body: some View {
        let known = register.kept.ideas.contains { $0.id == idea.id }
        NavigationStack {
            Form {
                if register.kept.open {
                    Section {
                        TextField("What is it?", text: $idea.title, axis: .vertical)
                            .font(Face.style(.headline))
                        TextField("Why, how, anything", text: $idea.body, axis: .vertical)
                            .lineLimit(4...)
                    }
                    Section {
                        Picker("Where it is", selection: $idea.status) {
                            ForEach(IdeaStatus.allCases) { Text($0.title).tag($0) }
                        }
                        .pickerStyle(.menu)
                    }
                    let rows = record.projects.filter { (!$0.isInside || idea.projects.contains($0.id)) && $0.kind != "idea" && ($0.status != "archived" || idea.projects.contains($0.id)) }
                        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
                    if !rows.isEmpty {
                        Section("Projects it belongs to") {
                            ForEach(rows) { row in
                                let on = idea.projects.contains(row.id)
                                Button {
                                    if on { idea.projects.removeAll { $0 == row.id } } else { idea.projects.append(row.id) }
                                } label: {
                                    HStack {
                                        Text(row.name).foregroundStyle(Ink.body)
                                        Spacer()
                                        if on { Image(systemName: "checkmark").foregroundStyle(Ink.violet) }
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .sensoryFeedback(.selection, trigger: on)
                                .accessibilityAddTraits(on ? .isSelected : [])
                            }
                        }
                    }
                    if known {
                        Section { Button("Delete", role: .destructive) { deleting = true } }
                    }
                } else {
                    Section {
                        Text(idea.title).font(Face.style(.headline)).foregroundStyle(Ink.head)
                        if !idea.body.isEmpty { Text(idea.body).foregroundStyle(Ink.body) }
                    }
                    Section {
                        LabeledContent("Where it is", value: idea.status.title)
                        let names = Self.names(idea, register, record.projects)
                        if !names.isEmpty { LabeledContent("Project", value: names.joined(separator: ", ")) }
                    } footer: {
                        Text("From the project record. Ideas can be added and changed here once the dashboard's server keeps them.")
                    }
                }
            }
            .scrollContentBackground(.hidden)
            .background(Ink.ground)
            .navigationTitle("Idea")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                if register.kept.open {
                    ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { register.save(idea, cloud: cloud); dismiss() }
                            .disabled(idea.isBlank)
                    }
                } else {
                    ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
                }
            }
            .confirmationDialog("Delete this idea?", isPresented: $deleting, titleVisibility: .visible) {
                Button("Delete", role: .destructive) { register.delete(idea, cloud: cloud); dismiss() }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

/// On a project's page: its ideas, then its Claude sessions.
struct ProjectRegister: View {
    let facts: ProjectFacts
    @Environment(RegisterStore.self) private var register
    @Environment(RecordStore.self) private var record

    var body: some View {
        let ideas = register.ideas(for: facts, record.projects)
        let sessions = register.sessions(facts.slug)
        VStack(alignment: .leading, spacing: 18) {
            IdeasList(ideas: ideas, starting: facts.slug.isEmpty ? [] : [facts.slug], none: facts.slug.isEmpty ? nil : "None yet for this one.")
            if !sessions.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    SectionHeader(title: "Claude", trailing: "\(sessions.count)")
                    Card(padding: 0) {
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(Array(sessions.enumerated()), id: \.element.id) { index, session in
                                if index > 0 { Hairline() }
                                ClaudeRow(session: session)
                            }
                        }
                    }
                }
            }
        }
    }

    /// Whether there is anything to show, so a list can leave the row out.
    static func any(_ facts: ProjectFacts, _ register: RegisterStore, _ record: [RecordProject]) -> Bool {
        register.kept.open || !register.ideas(for: facts, record).isEmpty || !register.sessions(facts.slug).isEmpty
    }
}

/// The Work tab's Ideas card.
struct IdeasCard: View {
    @Environment(RegisterStore.self) private var register
    @Environment(RecordStore.self) private var record

    var body: some View {
        IdeasList(ideas: register.ideas(record.projects), brief: true, none: "Nothing written down yet.")
    }
}
