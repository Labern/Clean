import SwiftUI

// MARK: - The record

/// The company's record of every project: `dash/ledger/projects.json` in Labern/paradoxica-hub,
/// the same file the dashboard's Projects tab reads. Read only here; it is edited by Claude in that repo.
nonisolated struct RecordFile: Codable, Equatable, Sendable {
    var version: Int?
    var updated: String?
    var projects: [RecordProject]
}

nonisolated struct RecordProject: Codable, Identifiable, Hashable, Sendable {
    nonisolated struct Payment: Codable, Hashable, Sendable {
        var model: String?
        var state: String?
        var price: String?
    }
    nonisolated struct Link: Codable, Hashable, Sendable {
        var label: String
        var url: String
    }
    nonisolated struct Event: Codable, Hashable, Sendable {
        var date: String
        var event: String
    }

    var id: String
    var name: String
    var kind: String?
    var status: String?
    var stage: String?
    var progress: Int?
    var summary: String?
    var next: String?
    var payment: Payment?
    var repos: [String]?
    var links: [Link]?
    var parent: String?
    var started: String?
    var touched: String?
    var tags: [String]?
    var history: [Event]?

    /// Days since it was last touched, nil when the record has no date.
    func idle(now: Date = .now) -> Int? {
        guard let day = touched.flatMap(Records.day) else { return nil }
        return Calendar.current.dateComponents([.day], from: day, to: now).day
    }
}

/// The groups the record is shown in, in the order they're shown.
nonisolated enum RecordStatus: String, CaseIterable, Identifiable, Sendable {
    case building, live, idea, paused, archived
    var id: String { rawValue }
    var title: String {
        switch self {
        case .building: "Building"
        case .live: "Live"
        case .idea: "Ideas"
        case .paused: "Paused"
        case .archived: "Archived"
        }
    }
}

extension RecordStatus {
    var colour: Color {
        switch self {
        case .building: Ink.violet
        case .live: Ink.ok
        case .idea: Ink.head
        case .paused, .archived: Ink.muted
        }
    }
}

nonisolated enum Records {
    /// Not touched for this many days, and not finished or shelved: shown under "Gone quiet".
    static let quietAfter = 14

    static func day(_ text: String) -> Date? {
        let parts = text.prefix(10).split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return Calendar.current.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }

    static func group(_ projects: [RecordProject], _ status: RecordStatus) -> [RecordProject] {
        projects
            .filter { ($0.status ?? "paused") == status.rawValue }
            .sorted { ($0.touched ?? "") > ($1.touched ?? "") }
    }

    /// Building or an idea, and not touched for two weeks: the reminders.
    static func quiet(_ projects: [RecordProject], now: Date = .now) -> [RecordProject] {
        projects
            .filter { ["building", "idea"].contains($0.status ?? "") && ($0.idle(now: now) ?? 0) >= quietAfter }
            .sorted { ($0.idle(now: now) ?? 0) > ($1.idle(now: now) ?? 0) }
    }

    static func matches(_ project: RecordProject, _ search: String) -> Bool {
        let words = search.lowercased().split(separator: " ")
        guard !words.isEmpty else { return true }
        let text = [project.name, project.summary, project.stage, project.next, project.kind,
                    (project.tags ?? []).joined(separator: " ")]
            .compactMap { $0 }.joined(separator: " ").lowercased()
        return words.allSatisfy { text.contains($0) }
    }

    /// What came out of this project.
    static func children(of project: RecordProject, in all: [RecordProject]) -> [RecordProject] {
        all.filter { $0.parent == project.id }
    }
}

// MARK: - Reading it

/// Reads the record from GitHub with the token given in Company › Connected to › GitHub
/// (the repo is private), and keeps the last answer on the device.
@MainActor @Observable final class RecordStore {
    static let repo = "Labern/paradoxica-hub"
    static let path = "dash/ledger/projects.json"
    /// main first; the command-centre branch until its pull request is merged.
    static let branches = ["main", "claude/command-centre"]

    private(set) var file: RecordFile? = nil
    private(set) var loading = false
    private(set) var problem = ""
    private(set) var fetched: Date? = nil
    @ObservationIgnored private let saved: URL

    var projects: [RecordProject] { file?.projects ?? [] }

    init() {
        let folder = URL.applicationSupportDirectory
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        saved = folder.appending(path: "record.json")
        if Launch.unlocked {
            // The cloud build's screenshots: example projects, never shown on a real device.
            file = RecordFile.sample
        } else if let data = try? Data(contentsOf: saved),
                  let kept = try? JSONDecoder().decode(RecordFile.self, from: data) {
            file = kept
        }
    }

    func refresh() async {
        guard !Launch.unlocked, !loading else { return }
        guard let token = Keychain.get(WorkStore.tokenName) else {
            problem = "Add a GitHub token in Company › Connected to › GitHub to read the record."
            return
        }
        loading = true
        defer { loading = false }
        var last = ""
        for branch in Self.branches {
            var parts = URLComponents(string: "https://api.github.com/repos/\(Self.repo)/contents/\(Self.path)")!
            parts.queryItems = [URLQueryItem(name: "ref", value: branch)]
            var request = URLRequest(url: parts.url!)
            request.setValue("application/vnd.github.raw+json", forHTTPHeaderField: "Accept")
            request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
            request.cachePolicy = .reloadIgnoringLocalCacheData
            do {
                let (data, response) = try await URLSession.shared.data(for: request)
                let code = (response as? HTTPURLResponse)?.statusCode ?? 0
                guard code == 200 else {
                    last = code == 404 ? "The record isn't on GitHub yet." : "GitHub answered \(code)."
                    continue
                }
                let read = try JSONDecoder().decode(RecordFile.self, from: data)
                file = read
                fetched = .now
                problem = ""
                try? data.write(to: saved, options: .atomic)
                return
            } catch {
                last = "Couldn't read the record."
            }
        }
        // A failed read keeps what was there.
        problem = last
    }
}

extension RecordFile {
    /// Example projects for the cloud build's screenshots only.
    static let sample = RecordFile(version: 1, updated: "2026-12-11", projects: [
        RecordProject(id: "hq", name: "Example HQ", kind: "app", status: "building", stage: "iPad layout in review",
                      progress: 70, summary: "An example app, shown only in the cloud build's screenshots.",
                      next: "Ship to TestFlight", payment: .init(model: "none", state: "Not sold"),
                      repos: ["Example/hq"], links: [.init(label: "Site", url: "https://example.com")],
                      parent: "first", started: "2026-07-01", touched: "2026-12-11", tags: ["ios"],
                      history: [.init(date: "2026-07-01", event: "Started"), .init(date: "2026-12-11", event: "iPad version")]),
        RecordProject(id: "first", name: "Example first app", kind: "app", status: "live", stage: "Released",
                      progress: 100, summary: "Where it all began.", next: "Windows version",
                      payment: .init(model: "paid", state: "Test mode", price: "£5"), started: "2026-06-18",
                      touched: "2026-12-10", history: [.init(date: "2026-06-18", event: "First release")]),
        RecordProject(id: "idea", name: "Example idea", kind: "idea", status: "idea", stage: "Written down",
                      summary: "An idea not touched for a while.", next: "Decide whether to start",
                      started: "2026-10-01", touched: "2026-10-02"),
        RecordProject(id: "old", name: "Example paused", kind: "site", status: "paused", stage: "On hold",
                      summary: "Paused in the summer.", started: "2026-06-01", touched: "2026-08-01"),
    ])
}

// MARK: - The command centre (iPad)

/// Every project the company has, from the record: grouped by where it stands, with the ones
/// gone quiet first. A list on the left, the chosen project on the right.
struct CommandCentre: View {
    @Environment(RecordStore.self) private var record
    @State private var selected: RecordProject.ID? = nil
    @State private var search = ""
    @State private var visibility: NavigationSplitViewVisibility = .all

    var body: some View {
        NavigationSplitView(columnVisibility: $visibility) {
            list
                .navigationSplitViewColumnWidth(min: 320, ideal: 380, max: 460)
        } detail: {
            NavigationStack {
                if let id = selected, let project = record.projects.first(where: { $0.id == id }) {
                    CommandDetail(project: project, all: record.projects) { selected = $0 }
                        .id(project.id)
                } else {
                    CommandOverview(projects: record.projects)
                }
            }
        }
        .navigationSplitViewStyle(.balanced)
        .task { await record.refresh() }
        .onAppear {
            if Launch.screen == "centre-project", selected == nil { selected = record.projects.first?.id }
        }
    }

    private var list: some View {
        let shown = record.projects.filter { Records.matches($0, search) }
        let quiet = search.isEmpty ? Records.quiet(shown) : []
        return List(selection: $selected) {
            Section {
                VStack(alignment: .leading, spacing: 14) {
                    Heading(title: "Command centre", detail: record.projects.isEmpty ? "" : "\(record.projects.count)")
                    SearchField(text: $search)
                    if !record.problem.isEmpty {
                        Text(record.problem)
                            .font(Face.style(.footnote))
                            .foregroundStyle(Ink.muted)
                    }
                }
                .listRowInsets(EdgeInsets(top: 4, leading: 4, bottom: 6, trailing: 4))
                .listRowBackground(Color.clear)
                .listRowSeparator(.hidden)
            }
            if !quiet.isEmpty {
                Section {
                    ForEach(quiet) { row($0, quiet: true) }
                } header: {
                    label("Gone quiet")
                }
            }
            ForEach(RecordStatus.allCases) { status in
                let group = Records.group(shown, status)
                if !group.isEmpty {
                    Section {
                        ForEach(group) { row($0, quiet: false) }
                    } header: {
                        label("\(status.title)  \(group.count)")
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .contentMargins(.top, 0, for: .scrollContent)
        .scrollContentBackground(.hidden)
        .background(Ink.ground)
        .toolbar(.hidden, for: .navigationBar)
        .refreshStars { await record.refresh() }
    }

    private func row(_ project: RecordProject, quiet: Bool) -> some View {
        let status = RecordStatus(rawValue: project.status ?? "") ?? .paused
        return NavigationLink(value: project.id) {
            HStack(spacing: 10) {
                Circle().fill(status.colour).frame(width: 8, height: 8)
                VStack(alignment: .leading, spacing: 2) {
                    Text(project.name)
                        .font(Face.style(.body, .semibold))
                        .foregroundStyle(Ink.head)
                        .lineLimit(1)
                    if let stage = project.stage, !stage.isEmpty {
                        Text(stage)
                            .font(Face.style(.caption))
                            .foregroundStyle(Ink.muted)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 6)
                if quiet, let idle = project.idle() {
                    Text("\(idle)d")
                        .font(Face.style(.caption, .semibold))
                        .monospacedDigit()
                        .foregroundStyle(Ink.hazard)
                }
            }
            .padding(.vertical, 2)
        }
        .listRowBackground(Ink.surface)
        .listRowSeparatorTint(Ink.line)
    }

    private func label(_ text: String) -> some View {
        Text(text)
            .font(Face.at(12, .semibold)).textCase(.uppercase).tracking(0.9)
            .foregroundStyle(Ink.muted)
    }
}

/// With nothing chosen: the counts, and what is being built right now.
struct CommandOverview: View {
    let projects: [RecordProject]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Heading(title: "Everything", detail: projects.isEmpty ? "" : "\(projects.count) projects")
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12)], spacing: 12) {
                    ForEach(RecordStatus.allCases) { status in
                        Card {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(status.title)
                                    .font(Face.at(12, .semibold)).textCase(.uppercase).tracking(0.9)
                                    .foregroundStyle(status.colour)
                                Text("\(Records.group(projects, status).count)")
                                    .figure(34, value: Double(Records.group(projects, status).count))
                                    .foregroundStyle(Ink.head)
                            }
                        }
                    }
                }
                let building = Records.group(projects, .building)
                if !building.isEmpty {
                    SectionHeader(title: "Building now")
                    ForEach(building) { project in
                        Card {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(project.name)
                                    .font(Face.style(.headline))
                                    .foregroundStyle(Ink.head)
                                if let next = project.next, !next.isEmpty {
                                    Text("Next: \(next)")
                                        .font(Face.style(.subheadline))
                                        .foregroundStyle(Ink.body)
                                }
                            }
                        }
                    }
                }
            }
            .page()
        }
        .scrollIndicators(.hidden)
        .background(Ink.ground)
        .toolbar(.hidden, for: .navigationBar)
    }
}

/// One project: where it stands, what's next, payment, where it came from, what came of it, its history.
struct CommandDetail: View {
    let project: RecordProject
    let all: [RecordProject]
    let open: (RecordProject.ID) -> Void
    @Environment(\.openURL) private var openURL

    var body: some View {
        let status = RecordStatus(rawValue: project.status ?? "") ?? .paused
        let parent = project.parent.flatMap { id in all.first { $0.id == id } }
        let children = Records.children(of: project, in: all)
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Heading(title: project.name, detail: project.kind?.capitalized ?? "")
                HStack(spacing: 8) {
                    Pill(text: status.title, color: status.colour)
                    if let idle = project.idle() {
                        Pill(text: idle == 0 ? "Touched today" : "Touched \(idle)d ago",
                             color: idle >= Records.quietAfter ? Ink.hazard : Ink.muted)
                    }
                    ForEach(project.links ?? [], id: \.self) { link in
                        if let url = URL(string: link.url) {
                            Button { openURL(url) } label: { Pill(text: "\(link.label) ↗", color: Ink.body) }
                                .buttonStyle(.plain)
                        }
                    }
                }
                if let summary = project.summary, !summary.isEmpty {
                    Text(summary)
                        .font(Face.style(.body))
                        .foregroundStyle(Ink.body)
                }

                // On iPad there's room for the two cards side by side; they stack when narrow.
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 12) { standing; payment }
                    VStack(alignment: .leading, spacing: 12) { standing; payment }
                }

                if parent != nil || !children.isEmpty {
                    SectionHeader(title: "Lineage")
                    Card {
                        VStack(alignment: .leading, spacing: 10) {
                            if let parent {
                                lineage("Came out of", parent)
                            }
                            ForEach(children) { lineage("Led to", $0) }
                        }
                    }
                }

                if let history = project.history, !history.isEmpty {
                    SectionHeader(title: "History")
                    Card {
                        VStack(alignment: .leading, spacing: 12) {
                            ForEach(Array(history.reversed().enumerated()), id: \.offset) { _, event in
                                HStack(alignment: .firstTextBaseline, spacing: 12) {
                                    Text(event.date)
                                        .font(Face.style(.caption, .semibold))
                                        .monospacedDigit()
                                        .foregroundStyle(Ink.muted)
                                        .frame(width: 84, alignment: .leading)
                                    Text(event.event)
                                        .font(Face.style(.subheadline))
                                        .foregroundStyle(Ink.body)
                                }
                            }
                        }
                    }
                }

                if let repos = project.repos, !repos.isEmpty {
                    SectionHeader(title: "Code")
                    Text(repos.joined(separator: "  ·  "))
                        .font(Face.style(.footnote))
                        .foregroundStyle(Ink.muted)
                }
            }
            .page()
        }
        .scrollIndicators(.hidden)
        .background(Ink.ground)
        .navigationBarTitleDisplayMode(.inline)
    }

    private var standing: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                Text("Where it stands")
                    .font(Face.at(12, .semibold)).textCase(.uppercase).tracking(0.9)
                    .foregroundStyle(Ink.muted)
                if let stage = project.stage, !stage.isEmpty {
                    Text(stage).font(Face.style(.subheadline)).foregroundStyle(Ink.head)
                }
                if let progress = project.progress {
                    Meter(done: progress, total: 100, color: Ink.violet)
                }
                if let next = project.next, !next.isEmpty {
                    Text("Next").font(Face.style(.caption, .semibold)).foregroundStyle(Ink.muted)
                    Text(next).font(Face.style(.subheadline)).foregroundStyle(Ink.body)
                }
            }
        }
    }

    private var payment: some View {
        Card {
            VStack(alignment: .leading, spacing: 10) {
                Text("Payment")
                    .font(Face.at(12, .semibold)).textCase(.uppercase).tracking(0.9)
                    .foregroundStyle(Ink.muted)
                let pay = project.payment
                Text([pay?.model?.capitalized, pay?.price].compactMap { $0 }.joined(separator: " · ").ifEmpty("None"))
                    .font(Face.style(.subheadline, .semibold))
                    .foregroundStyle(Ink.head)
                if let state = pay?.state, !state.isEmpty {
                    Text(state).font(Face.style(.footnote)).foregroundStyle(Ink.muted)
                }
            }
        }
    }

    private func lineage(_ title: String, _ other: RecordProject) -> some View {
        Button { open(other.id) } label: {
            HStack {
                Text(title).font(Face.style(.caption, .semibold)).foregroundStyle(Ink.muted)
                    .frame(width: 84, alignment: .leading)
                Text(other.name).font(Face.style(.subheadline, .semibold)).foregroundStyle(Ink.head)
                Spacer()
                Image(systemName: "chevron.right").font(Face.style(.caption, .bold)).foregroundStyle(Ink.muted)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

private extension String {
    func ifEmpty(_ other: String) -> String { isEmpty ? other : self }
}
