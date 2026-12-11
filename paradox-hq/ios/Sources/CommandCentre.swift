import SwiftUI

// MARK: - The record

/// The company's record of every project: `dash/ledger/projects.json` in Labern/paradoxica-hub,
/// the same file the dashboard's Projects tab reads. Read only here; it is edited by Claude in that repo.
/// Read through the server's `ledger` function it also carries when it was read and any problem.
nonisolated struct RecordFile: Codable, Equatable, Sendable {
    var version: Int?
    var updated: String?
    var projects: [RecordProject]
    var fetched: String? = nil
    var problem: String? = nil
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
    /// What GitHub and Claude say is happening on it, worked out on the server (pushes, Claude
    /// messages, the latest changes with their conversations). Absent until the server adds it.
    var live: Live? = nil
    /// Found by the server in recent pushes, not yet written into the record.
    var auto: Bool? = nil

    nonisolated struct Live: Codable, Hashable, Sendable {
        var lastPush: String?
        var pushes7: Int?
        var pushes30: Int?
        var claude7: Int?
        var recent: [Change]?
        var active: Bool?
    }
    nonisolated struct Change: Codable, Hashable, Sendable {
        var date: String?
        var line: String?
        var link: String?
        var session: String?
        /// Where the conversation that made it opens, when there is one.
        var claude: URL? {
            if let session, session.hasPrefix("https://") { return URL(string: session) }
            if let session, !session.isEmpty { return URL(string: "https://claude.ai/code/\(session)") }
            return nil
        }
    }

    /// The last day anything happened to it: the record's own date, or a later push.
    var lastDay: String? { [touched, live?.lastPush].compactMap { $0 }.max() }

    /// Days since it was last touched, nil when the record has no date.
    func idle(now: Date = .now) -> Int? {
        guard let day = lastDay.flatMap(Records.day) else { return nil }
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
            .sorted { ($0.lastDay ?? "") > ($1.lastDay ?? "") }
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

/// Reads the record the way every PARADOX client does: through the dashboard (the `ledger` server
/// function, then the last reading saved for every device), so the iPhone, the iPad, the Mac and the site
/// show the same thing. Without a sign-in it reads the file from GitHub with the token given in
/// Company › Connected to › GitHub. The last good answer is kept on the device.
@MainActor @Observable final class RecordStore {
    static let repo = "Labern/paradoxica-hub"
    static let path = "dash/ledger/projects.json"
    static let branch = "main"

    private(set) var file: RecordFile? = nil
    private(set) var loading = false
    private(set) var problem = ""
    private(set) var fetched: Date? = nil
    /// Where the record on show came from: "Dashboard" or "GitHub".
    private(set) var via = ""
    @ObservationIgnored private let saved: URL

    var projects: [RecordProject] { file?.projects ?? [] }

    init() {
        let folder = URL.applicationSupportDirectory
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        saved = folder.appending(path: "record.json")
        if Launch.unlocked {
            // The cloud build's screenshots: example projects, never shown on a real device.
            file = RecordFile.sample
            via = "Example"
        } else if let data = try? Data(contentsOf: saved),
                  let kept = try? JSONDecoder().decode(RecordFile.self, from: data) {
            file = kept
        }
    }

    /// `fresh` asks the server to read GitHub again (pull to refresh); otherwise its last reading will do.
    func refresh(cloud: CloudSync, fresh: Bool = false) async {
        guard !Launch.unlocked, !loading else { return }
        loading = true
        defer { loading = false }
        var why = ""
        do {
            if let data = try await cloud.record(fresh: fresh) {
                let read = try JSONDecoder().decode(RecordFile.self, from: data)
                if !read.projects.isEmpty {
                    keep(read, data: data, via: "Dashboard")
                    problem = read.problem ?? ""
                    return
                }
                why = read.problem ?? ""
            }
        } catch {
            why = "Couldn't reach the dashboard."
        }
        await fromGitHub(otherwise: why)
    }

    private func fromGitHub(otherwise why: String) async {
        guard let token = Keychain.get(WorkStore.tokenName) else {
            problem = why.isEmpty ? "Sign in to the dashboard, or add a GitHub token in Company › Connected to › GitHub." : why
            return
        }
        var parts = URLComponents(string: "https://api.github.com/repos/\(Self.repo)/contents/\(Self.path)")!
        parts.queryItems = [URLQueryItem(name: "ref", value: Self.branch)]
        var request = URLRequest(url: parts.url!)
        request.setValue("application/vnd.github.raw+json", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.cachePolicy = .reloadIgnoringLocalCacheData
        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard code == 200 else {
                problem = code == 404 ? "GitHub could not find the projects file." : "GitHub answered \(code)."
                return
            }
            keep(try JSONDecoder().decode(RecordFile.self, from: data), data: data, via: "GitHub")
            problem = ""
        } catch {
            // A failed read keeps what was there.
            problem = "Couldn't read the record."
        }
    }

    private func keep(_ read: RecordFile, data: Data, via: String) {
        file = read
        fetched = .now
        self.via = via
        try? data.write(to: saved, options: .atomic)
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
                      history: [.init(date: "2026-07-01", event: "Started"), .init(date: "2026-12-11", event: "iPad version")],
                      live: .init(lastPush: "2026-12-11", pushes7: 9, pushes30: 31, claude7: 140,
                                  recent: [.init(date: "2026-12-11", line: "Added: the iPad version", link: nil, session: "session_example"),
                                           .init(date: "2026-12-10", line: "Fixed: sign-in kept", link: nil, session: nil)],
                                  active: true)),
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

// MARK: - The command centre

/// A project in the record, opened from a list.
struct RecordRoute: Hashable {
    let id: String
}

/// Every project the company has, from the record: grouped by where it stands, with the ones gone quiet
/// first. On iPad a list with the chosen project beside it (a section of its own); on iPhone a list that
/// opens each project as a page (from Company).
struct CommandCentre: View {
    @Environment(RecordStore.self) private var record
    @Environment(CloudSync.self) private var cloud
    @Environment(\.horizontalSizeClass) private var size
    @State private var selected: RecordRoute? = nil
    @State private var search = ""

    private var wide: Bool { size == .regular }

    var body: some View {
        Group {
            if wide {
                NavigationSplitView {
                    list
                        .navigationSplitViewColumnWidth(min: Wide.listMin, ideal: Wide.listIdeal, max: Wide.listMax)
                        .toolbar(.hidden, for: .navigationBar)
                } detail: {
                    NavigationStack {
                        if let id = selected?.id, let project = record.projects.first(where: { $0.id == id }) {
                            CommandDetail(project: project, all: record.projects) { selected = RecordRoute(id: $0) }
                                .id(project.id)
                        } else {
                            CommandOverview(projects: record.projects)
                        }
                    }
                }
                .navigationSplitViewStyle(.balanced)
            } else {
                // Pushed from Company: each project opens as a page of its own.
                list
                    .navigationTitle("Command centre")
                    .navigationBarTitleDisplayMode(.inline)
                    .navigationDestination(for: RecordRoute.self) { route in
                        if let project = record.projects.first(where: { $0.id == route.id }) {
                            CommandDetail(project: project, all: record.projects, open: nil)
                        }
                    }
            }
        }
        .task { await record.refresh(cloud: cloud) }
        .onAppear {
            if Launch.screen == "centre-project", selected == nil {
                selected = record.projects.first.map { RecordRoute(id: $0.id) }
            }
        }
    }

    /// On iPad the list carries the choice shown beside it; on iPhone a tap pushes the page.
    private var list: some View {
        Group {
            if wide {
                List(selection: $selected) { rows }
            } else {
                List { rows }
            }
        }
        .listStyle(.insetGrouped)
        .contentMargins(.top, 0, for: .scrollContent)
        .scrollContentBackground(.hidden)
        .background(Ink.ground)
        .refreshStars { await record.refresh(cloud: cloud, fresh: true) }
    }

    @ViewBuilder
    private var rows: some View {
        let shown = record.projects.filter { Records.matches($0, search) }
        let quiet = search.isEmpty ? Records.quiet(shown) : []
            Section {
                VStack(alignment: .leading, spacing: 14) {
                    if wide {
                        Heading(title: "Command centre", detail: record.projects.isEmpty ? "" : "\(record.projects.count)")
                    }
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
            if let fetched = record.fetched, !record.via.isEmpty {
                Text("\(record.via) · read \(fetched.formatted(.relative(presentation: .named)))")
                    .font(Face.style(.caption))
                    .foregroundStyle(Ink.idle)
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            }
    }

    private func row(_ project: RecordProject, quiet: Bool) -> some View {
        let status = RecordStatus(rawValue: project.status ?? "") ?? .paused
        return NavigationLink(value: RecordRoute(id: project.id)) {
            HStack(spacing: 10) {
                Circle().fill(status.colour).frame(width: 8, height: 8)
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(project.name)
                            .font(Face.style(.body, .semibold))
                            .foregroundStyle(Ink.head)
                            .lineLimit(1)
                        if project.auto == true {
                            Pill(text: "New", color: Ink.ok)
                        }
                    }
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
                } else if project.live?.active == true {
                    Image(systemName: "bolt.fill")
                        .font(Face.style(.caption))
                        .foregroundStyle(Ink.violet)
                        .accessibilityLabel("Being worked on")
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

/// With nothing chosen (iPad): the counts, and what is being built right now.
struct CommandOverview: View {
    let projects: [RecordProject]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Heading(title: "Everything", detail: projects.isEmpty ? "" : "\(projects.count) projects")
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12)], spacing: 12) {
                    ForEach(RecordStatus.allCases) { status in
                        let count = Records.group(projects, status).count
                        Card {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(status.title)
                                    .font(Face.at(12, .semibold)).textCase(.uppercase).tracking(0.9)
                                    .foregroundStyle(status.colour)
                                Text("\(count)")
                                    .figure(34, value: Double(count))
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

/// One project: where it stands, what's next, payment, what GitHub and Claude say is happening, where it
/// came from, what came of it, its history. `open` picks another project beside the list (iPad); without
/// it, lineage pushes the other project's page (iPhone).
struct CommandDetail: View {
    let project: RecordProject
    let all: [RecordProject]
    let open: ((String) -> Void)?
    @Environment(\.openURL) private var openURL

    var body: some View {
        let status = RecordStatus(rawValue: project.status ?? "") ?? .paused
        let parent = project.parent.flatMap { id in all.first { $0.id == id } }
        let children = Records.children(of: project, in: all)
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Heading(title: project.name, detail: project.kind?.capitalized ?? "")
                ScrollView(.horizontal) {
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
                }
                .scrollIndicators(.hidden)
                if let summary = project.summary, !summary.isEmpty {
                    Text(summary)
                        .font(Face.style(.body))
                        .foregroundStyle(Ink.body)
                }

                // Side by side where there's room (iPad); stacked on the phone.
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 12) { standing.frame(minWidth: 260); payment.frame(minWidth: 200) }
                    VStack(alignment: .leading, spacing: 12) { standing; payment }
                }

                if let live = project.live {
                    activity(live)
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

    /// Pushes and Claude messages, then the latest changes, each with its conversation one tap away.
    @ViewBuilder
    private func activity(_ live: RecordProject.Live) -> some View {
        SectionHeader(title: "Activity")
        Card {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .firstTextBaseline, spacing: 24) {
                    figure(live.pushes7, "Pushed, 7 days")
                    figure(live.pushes30, "Pushed, 30 days")
                    figure(live.claude7, "Claude, 7 days")
                }
                if let lastPush = live.lastPush {
                    Text("Last push \(lastPush)")
                        .font(Face.style(.caption))
                        .foregroundStyle(Ink.muted)
                }
                ForEach(Array((live.recent ?? []).prefix(8).enumerated()), id: \.offset) { _, change in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Text(change.date ?? "")
                            .font(Face.style(.caption, .semibold))
                            .monospacedDigit()
                            .foregroundStyle(Ink.muted)
                            .frame(width: 84, alignment: .leading)
                        Text(change.line ?? "")
                            .font(Face.style(.subheadline))
                            .foregroundStyle(Ink.body)
                            .lineLimit(2)
                        Spacer(minLength: 6)
                        // Opening Claude is an option beside the line, never the tap on it.
                        if let claude = change.claude {
                            Button("Open in Claude") { openURL(claude) }
                                .font(Face.style(.caption, .semibold))
                                .buttonStyle(.borderless)
                        }
                    }
                }
            }
        }
    }

    private func figure(_ value: Int?, _ title: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text("\(value ?? 0)")
                .figure(26, value: Double(value ?? 0))
                .foregroundStyle(Ink.head)
            Text(title)
                .font(Face.style(.caption))
                .foregroundStyle(Ink.muted)
        }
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

    @ViewBuilder
    private func lineage(_ title: String, _ other: RecordProject) -> some View {
        let label = HStack {
            Text(title).font(Face.style(.caption, .semibold)).foregroundStyle(Ink.muted)
                .frame(width: 84, alignment: .leading)
            Text(other.name).font(Face.style(.subheadline, .semibold)).foregroundStyle(Ink.head)
            Spacer()
            Image(systemName: "chevron.right").font(Face.style(.caption, .bold)).foregroundStyle(Ink.muted)
        }
        .contentShape(Rectangle())
        if let open {
            Button { open(other.id) } label: { label }
                .buttonStyle(.plain)
        } else {
            NavigationLink(value: RecordRoute(id: other.id)) { label }
                .buttonStyle(.plain)
        }
    }
}

private extension String {
    func ifEmpty(_ other: String) -> String { isEmpty ? other : self }
}
