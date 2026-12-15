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
    /// Every version ever pushed, counted by the server in each time frame (all projects together).
    var totals: RecordFrames? = nil
    /// Every dated event of every project, newest first: the line in Chronology.
    var chronology: [RecordMoment]? = nil
    /// How far the server has got through the whole history.
    var counted: RecordCounted? = nil
}

/// Versions, and how many of them were made with Claude.
nonisolated struct RecordTally: Codable, Hashable, Sendable {
    var n: Int
    var c: Int
}

/// The same count in every time frame, and the day of the first version.
nonisolated struct RecordFrames: Codable, Hashable, Sendable {
    var today: RecordTally?
    var week: RecordTally?
    var month: RecordTally?
    var year: RecordTally?
    var all: RecordTally?
    var first: String?

    subscript(_ frame: RecordFrame) -> RecordTally {
        let found: RecordTally? = switch frame {
        case .today: today
        case .week: week
        case .month: month
        case .year: year
        case .all: all
        }
        return found ?? RecordTally(n: 0, c: 0)
    }
}

/// One event on the line: a start, a release, a redesign, an idea, a note.
nonisolated struct RecordMoment: Codable, Hashable, Sendable {
    var date: String
    var id: String?
    var name: String?
    var type: String?
    var text: String?
    var link: String?
}

nonisolated struct RecordCounted: Codable, Hashable, Sendable {
    var complete: Bool?
    var read: Int?
    var repos: Int?
    var fetched: String?
    var problem: String?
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
        /// started, shipped, released, idea, redesign, milestone or note.
        var type: String? = nil
    }

    /// The build out on one platform, kept by hand in the record.
    nonisolated struct Out: Codable, Hashable, Sendable {
        var platform: String?
        var version: String?
        var date: String?
        var note: String?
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
    /// Written for the register when its own rules would get them wrong (`ProjectFacts.init(record:)`).
    var site: String? = nil
    var repo: String? = nil
    var isPublic: Bool? = nil
    var platforms: [String]? = nil
    var history: [Event]?
    /// What GitHub and Claude say is happening on it, worked out on the server (pushes, Claude
    /// messages, the latest changes with their conversations). Absent until the server adds it.
    var live: Live? = nil
    /// Found by the server in recent pushes, not yet written into the record.
    var auto: Bool? = nil
    var versions: [Out]? = nil

    enum CodingKeys: String, CodingKey {
        case id, name, kind, status, stage, progress, summary, next, payment, repos, links, parent, started, touched, tags
        case site, repo, platforms, history, live, auto, versions
        case isPublic = "public"
    }

    nonisolated struct Live: Codable, Hashable, Sendable {
        var lastPush: String?
        var pushes7: Int?
        var pushes30: Int?
        var claude7: Int?
        var recent: [Change]?
        var active: Bool?
        /// Its versions in every time frame, from the server's count of the whole history.
        var frames: RecordFrames? = nil
        /// What GitHub shows happened to it: began, releases, versions that say they shipped.
        var milestones: [RecordMoment]? = nil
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

    /// One status's projects, last touched first; in a time frame shorter than all time, the most versions
    /// in that frame first (as the site sorts them), the last touched breaking ties.
    static func group(_ projects: [RecordProject], _ status: RecordStatus, by frame: RecordFrame = .all) -> [RecordProject] {
        let recent = projects
            .filter { ($0.status ?? "paused") == status.rawValue }
            .sorted { ($0.lastDay ?? "") > ($1.lastDay ?? "") }
        guard frame != .all else { return recent }
        let count = { (p: RecordProject) in p.live?.frames?[frame].n ?? 0 }
        return recent.enumerated()
            .sorted { count($0.element) != count($1.element) ? count($0.element) > count($1.element) : $0.offset < $1.offset }
            .map(\.element)
    }

    /// What goes on the line: the server's chronology, or every project's history until it sends one.
    static func moments(_ file: RecordFile?) -> [RecordMoment] {
        if let chronology = file?.chronology { return chronology }
        return (file?.projects ?? [])
            .flatMap { p in (p.history ?? []).map { RecordMoment(date: $0.date, id: p.id, name: p.name, type: $0.type ?? "note", text: $0.event) } }
            .sorted { $0.date > $1.date }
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

    /// What came out of this project. The things inside it are listed apart (`within`).
    static func children(of project: RecordProject, in all: [RecordProject]) -> [RecordProject] {
        all.filter { $0.parent == project.id && !$0.isInside }
    }

    // A thing found on the site (a page, a game, one of many homepages) lives inside the project it
    // belongs to: counted on that project's row and listed when it is opened, as on the site
    // (`inside`, `insideOf` and `tallyOf` in dash/site/js/projects.js).

    /// The projects that stand on their own, without life off the screen (the Summary has that). One whose parent isn't in the record stays in the list,
    /// so nothing can disappear.
    static func listed(_ all: [RecordProject]) -> [RecordProject] {
        let ids = Set(all.map(\.id))
        return all.filter { !$0.isLife && (!$0.isInside || !ids.contains($0.parent ?? "")) }
    }

    /// What sits inside this project, by name, with 2 before 10.
    static func within(_ project: RecordProject, in all: [RecordProject]) -> [RecordProject] {
        all.filter { $0.isInside && $0.parent == project.id }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// "5 live · 2 paused · 1 removed"
    static func tally(_ projects: [RecordProject]) -> String {
        RecordStatus.allCases.compactMap { status in
            let count = projects.filter { ($0.status ?? "paused") == status.rawValue }.count
            return count == 0 ? nil : "\(count) \(status == .archived ? "removed" : status.title.lowercased())"
        }.joined(separator: " · ")
    }

    /// The line without the events of things inside a project, which would bury the rest.
    static func moments(_ file: RecordFile?, listedOnly: Bool) -> [RecordMoment] {
        guard listedOnly, let all = file?.projects else { return moments(file) }
        let tucked = Set(all.map(\.id)).subtracting(listed(all).map(\.id))
        return moments(file).filter { !tucked.contains($0.id ?? "") }
    }
}

extension RecordProject {
    /// Part of its parent project rather than a project of its own.
    nonisolated var isInside: Bool { !(parent ?? "").isEmpty && (tags ?? []).contains("inside") }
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
    /// Signed out: an answer already on its way is dropped. The next refresh opens it again.
    @ObservationIgnored private var shut = false

    func clear() {
        guard !Launch.unlocked else { return }
        shut = true
        file = nil
        fetched = nil
        via = ""
        problem = ""
        try? FileManager.default.removeItem(at: saved)
    }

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
        shut = false
        defer { loading = false }
        var why = ""
        do {
            if cloud.available, cloud.signedIn { why = "The dashboard's server doesn't send projects yet. A GitHub token in Company › Connected to › GitHub reads them now." }
            if let got = try await cloud.record(fresh: fresh) {
                let (data, when) = (got.data, got.read)
                let read = try JSONDecoder().decode(RecordFile.self, from: data)
                if !read.projects.isEmpty {
                    keep(read, data: data, via: "Dashboard", read: when)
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
            let (data, response) = try await URLSession.unkept.data(for: request)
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

    /// The time frame every count is shown in: the synced setting `projects-frame`, as on the site.
    private(set) var frame: RecordFrame = RecordFrame(rawValue: UserDefaults.standard.string(forKey: RecordFrame.key) ?? "") ?? .week

    /// Shows the record in another time frame, here and on every other device.
    func choose(_ frame: RecordFrame, cloud: CloudSync) {
        guard frame != self.frame else { return }
        self.frame = frame
        UserDefaults.standard.set(frame.rawValue, forKey: RecordFrame.key)
        Task { await cloud.save(setting: RecordFrame.key, frame.rawValue) }
    }

    /// Takes the time frame last chosen on any device.
    func pullFrame(cloud: CloudSync) async {
        guard let text = await cloud.setting(RecordFrame.key), let chosen = RecordFrame(rawValue: text) else { return }
        frame = chosen
        UserDefaults.standard.set(text, forKey: RecordFrame.key)
    }

    /// Read more than a minute ago (or never): the site asks afresh then, and so does this.
    var stale: Bool { fetched.map { Date.now.timeIntervalSince($0) > 60 } ?? true }

    /// Opens the record: the last reading at once, then afresh when that one is old.
    func open(cloud: CloudSync) async {
        await refresh(cloud: cloud)
        if stale, !Launch.unlocked { await refresh(cloud: cloud, fresh: true) }
    }

    private func keep(_ read: RecordFile, data: Data, via: String, read when: Date? = nil) {
        guard !shut else { return }
        file = read
        fetched = when ?? .now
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
                      history: [.init(date: "2026-07-01", event: "Started", type: "started"),
                                .init(date: "2026-12-11", event: "iPad version", type: "redesign")],
                      live: .init(lastPush: "2026-12-11", pushes7: 9, pushes30: 31, claude7: 140,
                                  recent: [.init(date: "2026-12-11", line: "Added: the iPad version", link: nil, session: "session_example"),
                                           .init(date: "2026-12-10", line: "Fixed: sign-in kept", link: nil, session: nil)],
                                  active: true,
                                  frames: .init(today: .init(n: 4, c: 4), week: .init(n: 9, c: 7), month: .init(n: 31, c: 22),
                                                year: .init(n: 212, c: 140), all: .init(n: 212, c: 140), first: "2026-07-01"),
                                  milestones: [.init(date: "2026-12-11", type: "milestone", text: "Shipped the iPad version to TestFlight"),
                                               .init(date: "2026-07-01", type: "started", text: "Began")]),
                      versions: [.init(platform: "iPhone", version: "1.2", date: "2026-12-11", note: "Installed from the Mac"),
                                 .init(platform: "Web", version: "live", date: nil, note: nil)]),
        RecordProject(id: "first", name: "Example first app", kind: "app", status: "live", stage: "Released",
                      progress: 100, summary: "Where it all began.", next: "Windows version",
                      payment: .init(model: "paid", state: "Test mode", price: "£5"), started: "2026-06-18",
                      touched: "2026-12-10", history: [.init(date: "2026-06-18", event: "First release")]),
        RecordProject(id: "page-10", name: "Example page 10", kind: "site", status: "live", stage: "On the site, unlisted",
                      links: [.init(label: "Open", url: "https://example.com/10")], parent: "first",
                      started: "2026-12-09", touched: "2026-12-10", tags: ["inside"]),
        RecordProject(id: "page-2", name: "Example page 2", kind: "site", status: "archived", stage: "Taken down",
                      links: [.init(label: "Open", url: "https://example.com/2")], parent: "first",
                      started: "2026-12-09", touched: "2026-12-10", tags: ["inside"]),
        RecordProject(id: "idea", name: "Example idea", kind: "idea", status: "idea", stage: "Written down",
                      summary: "An idea not touched for a while.", next: "Decide whether to start",
                      started: "2026-10-01", touched: "2026-10-02"),
        RecordProject(id: "held", name: "Example waiting", kind: "app", status: "building", stage: "Built",
                      next: "One signature", started: "2026-11-01", touched: "2026-12-01", tags: ["waiting"]),
        RecordProject(id: "house", name: "Example house", kind: "life", status: "building", stage: "Boiler booked",
                      touched: "2026-12-05"),
        RecordProject(id: "old", name: "Example paused", kind: "site", status: "paused", stage: "On hold",
                      summary: "Paused in the summer.", started: "2026-06-01", touched: "2026-08-01"),
    ],
    totals: .init(today: .init(n: 6, c: 5), week: .init(n: 24, c: 18), month: .init(n: 96, c: 70),
                  year: .init(n: 672, c: 410), all: .init(n: 672, c: 410), first: "2026-06-01"),
    chronology: [
        .init(date: "2026-12-11", id: "hq", name: "Example HQ", type: "redesign", text: "iPad version"),
        .init(date: "2026-12-10", id: "first", name: "Example first app", type: "released", text: "Version 2 released"),
        .init(date: "2026-12-09", id: "hq", name: "Example HQ", type: "milestone", text: "Command centre"),
        .init(date: "2026-12-08", id: "idea", name: "Example idea", type: "idea", text: "Written down again"),
        .init(date: "2026-12-06", id: "first", name: "Example first app", type: "shipped", text: "Windows build"),
        .init(date: "2026-12-05", id: "old", name: "Example paused", type: "note", text: "Paused for now"),
    ],
    counted: .init(complete: true, read: 63, repos: 63))
}

// MARK: - The command centre

/// A project in the record, opened from a list.
struct RecordRoute: Hashable {
    let id: String
}

/// A project opened from the line on the phone.
struct MomentRoute: Hashable {
    let id: String
}

/// Every project the company has, from the record: grouped by where it stands, with the ones gone quiet
/// first. On iPad a list with the chosen project beside it (a section of its own); on iPhone a list that
/// opens each project as a page (from Company).
struct CommandCentre: View {
    @Environment(RecordStore.self) private var record
    @Environment(RegisterStore.self) private var register
    @Environment(CloudSync.self) private var cloud
    @Environment(\.horizontalSizeClass) private var size
    /// On iPad, the projects opened over the canvas.
    @State private var path: [RecordRoute] = []
    @Namespace private var space
    @State private var search = ""
    /// The Summary first, as on the site; then the groups; then every event on one line.
    @State private var view: Show = Launch.screen == "centre-line" ? .line : Launch.screen == "centre-projects" ? .projects : .summary
    /// A project opened from the line on the phone.
    @State private var pushed: MomentRoute? = nil

    private var wide: Bool { size == .regular }
    private var line: Bool { view == .line }

    enum Show: String, CaseIterable, Identifiable {
        case summary = "Summary", projects = "Projects", line = "Chronology"
        var id: Self { self }
    }

    private var picker: some View {
        Picker("Show", selection: $view) {
            ForEach(Show.allCases) { Text($0.rawValue).tag($0) }
        }
        .pickerStyle(.segmented)
        .sensoryFeedback(.selection, trigger: view)
    }

    /// Life off the screen isn't a thing made.
    private var made: Int { record.projects.count { !$0.isLife } }

    var body: some View {
        Group {
            if wide {
                NavigationStack(path: $path) {
                    canvas
                        .navigationDestination(for: RecordRoute.self) { route in
                            if let project = record.projects.first(where: { $0.id == route.id }) {
                                CommandDetail(project: project, all: record.projects) { path.append(RecordRoute(id: $0)) }
                                    .navigationTransition(.zoom(sourceID: route.id, in: space))
                            }
                        }
                }
            } else {
                // Pushed from Company: each project opens as a page of its own.
                list
                    .navigationTitle("Command centre")
                    .navigationBarTitleDisplayMode(.inline)
                    .navigationDestination(item: $pushed) { route in
                        if let project = record.projects.first(where: { $0.id == route.id }) {
                            CommandDetail(project: project, all: record.projects, open: nil)
                        }
                    }
            }
        }
        .task {
            await record.pullFrame(cloud: cloud)
            await record.open(cloud: cloud)
        }
        .onAppear {
            if Launch.screen == "centre-project", path.isEmpty, let first = record.projects.first {
                path = [RecordRoute(id: first.id)]
                if !wide { pushed = MomentRoute(id: first.id) }
            }
        }
    }

    /// iPad: the whole record on one page. Every group in as many columns as fit; a tap opens the project to the whole screen.
    private var canvas: some View {
        // A search looks inside projects too; the plain page doesn't.
        let shown = search.isEmpty ? Records.listed(record.projects) : record.projects.filter { Records.matches($0, search) }
        let quiet = search.isEmpty ? Records.quiet(shown) : []
        return ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                Heading(title: "Command centre", detail: record.projects.isEmpty ? "" : "\(made) things made")
                HStack(alignment: .top, spacing: 18) {
                    if view != .summary { FrameBar() }
                    VStack(spacing: 10) {
                        picker
                        if view == .projects { SearchField(text: $search, place: .centre) }
                    }
                    .frame(maxWidth: 420)
                }
                if !record.problem.isEmpty {
                    Text(record.problem).font(Face.style(.footnote)).foregroundStyle(Ink.muted)
                }
                if view == .summary {
                    SummaryView(projects: record.projects, open: open)
                } else if line {
                    Card { ChronologyLine(moments: moments, frame: record.frame, open: open) }
                } else {
                    if search.isEmpty { CommandCounts(projects: shown) }
                    if !quiet.isEmpty { group("Gone quiet", quiet, quiet: true) }
                    ForEach(RecordStatus.allCases) { status in
                        let some = Records.group(shown, status, by: record.frame)
                        if !some.isEmpty { group(status.title, some, quiet: false) }
                        if status == .building, search.isEmpty, !moments.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                SectionHeader(title: "Chronology", trailing: record.frame.title)
                                Card { ChronologyLine(moments: moments, frame: record.frame, open: open) }
                            }
                        }
                    }
                }
                if let fetched = record.fetched, !record.via.isEmpty {
                    Text("\(record.via) · read \(fetched.formatted(.relative(presentation: .named)))")
                        .font(Face.style(.caption))
                        .foregroundStyle(Ink.idle)
                }
            }
            .page(width: Wide.full)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .statusBarFade()
        .background(Ink.ground)
        .toolbar(.hidden, for: .navigationBar)
        .refreshStars { await record.refresh(cloud: cloud, fresh: true) }
    }

    private func open(_ id: String) { path.append(RecordRoute(id: id)) }

    private func group(_ title: String, _ projects: [RecordProject], quiet: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            SectionHeader(title: title, trailing: "\(projects.count)")
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 300), spacing: 14, alignment: .top)], spacing: 14) {
                ForEach(projects) { project in
                    Button { open(project.id) } label: { Card { words(project, quiet: quiet) } }
                        .buttonStyle(.plain)
                        .pointer()
                        // One gone quiet is on the page twice; the page grows from its place in its own group.
                        .matchedTransitionSource(id: quiet ? "quiet-\(project.id)" : project.id, in: space)
                }
            }
        }
    }

    private var list: some View {
        List { rows }
        .listStyle(.insetGrouped)
        .contentMargins(.top, 0, for: .scrollContent)
        .scrollContentBackground(.hidden)
        .background(Ink.ground)
        .refreshStars { await record.refresh(cloud: cloud, fresh: true) }
    }

    @ViewBuilder
    private var rows: some View {
        // A search looks inside projects too; the plain list doesn't.
        let shown = search.isEmpty ? Records.listed(record.projects) : record.projects.filter { Records.matches($0, search) }
        let quiet = search.isEmpty ? Records.quiet(shown) : []
            Section {
                VStack(alignment: .leading, spacing: 14) {
                    picker
                    if view != .summary { FrameBar() }
                    if view == .projects { SearchField(text: $search, place: .centre) }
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
            if view == .summary {
                SummaryView(projects: record.projects) { pushed = MomentRoute(id: $0) }
                    .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 8, trailing: 0))
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
            } else if line {
                Section {
                    ChronologyLine(moments: moments, frame: record.frame) { pushed = MomentRoute(id: $0) }
                        .listRowInsets(EdgeInsets(top: 8, leading: 0, bottom: 8, trailing: 0))
                        .listRowBackground(Ink.surface)
                }
            } else {
            if !quiet.isEmpty {
                Section {
                    ForEach(quiet) { row($0, quiet: true) }
                } header: {
                    label("Gone quiet")
                }
            }
            ForEach(RecordStatus.allCases) { status in
                let group = Records.group(shown, status, by: record.frame)
                if !group.isEmpty {
                    Section {
                        ForEach(group) { row($0, quiet: false) }
                    } header: {
                        label("\(status.title)  \(group.count)")
                    }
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
        // The page itself, not a route: this list is pushed by Company, and a link carrying a value
        // from there opened nothing (seen in the Simulator, 2026-12-15).
        NavigationLink { CommandDetail(project: project, all: record.projects, open: nil) } label: { words(project, quiet: quiet) }
            .listRowBackground(Ink.surface)
            .listRowSeparatorTint(Ink.line)
    }

    /// What a project says for itself in a list.
    private func words(_ project: RecordProject, quiet: Bool) -> some View {
        let status = RecordStatus(rawValue: project.status ?? "") ?? .paused
        return HStack(spacing: 10) {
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
                // Public or not, its site and its repo, as on every row of the site.
                let facts = register.facts(project)
                let line = [facts.isPublic ? "Public" : "", facts.version, facts.siteTitle, facts.repoTitle].filter { !$0.isEmpty }
                if !line.isEmpty {
                    Text(line.joined(separator: " · "))
                        .font(Face.style(.caption))
                        .foregroundStyle(Ink.muted)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                let within = Records.within(project, in: record.projects)
                if !within.isEmpty {
                    Text("\(Text("\(within.count) inside").foregroundStyle(Ink.violet))  \(Records.tally(within))")
                        .font(Face.style(.caption))
                        .foregroundStyle(Ink.muted)
                        .lineLimit(1)
                }
                if let words = project.live?.frames?[record.frame].words, !words.isEmpty {
                    Text("● \(words)")
                        .font(Face.style(.caption))
                        .foregroundStyle(Ink.ok)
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

    private func label(_ text: String) -> some View {
        Text(text)
            .font(Face.at(12, .semibold)).textCase(.uppercase).tracking(0.9)
            .foregroundStyle(Ink.muted)
    }

    /// The server's chronology, or, before it sends one, every project's own history.
    private var moments: [RecordMoment] { Records.moments(record.file, listedOnly: true) }
}

/// iPad: how many projects stand where, in large figures across the page.
struct CommandCounts: View {
    let projects: [RecordProject]

    var body: some View {
        HStack(alignment: .top, spacing: 14) {
            ForEach(RecordStatus.allCases) { status in
                let count = Records.group(projects, status).count
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(count)")
                        .figure(52, value: Double(count))
                        .foregroundStyle(count == 0 ? Ink.idle : Ink.head)
                    HStack(spacing: 6) {
                        Circle().fill(status.colour).frame(width: 8, height: 8)
                        Text(status.title)
                            .font(Face.style(.subheadline, .semibold))
                            .foregroundStyle(Ink.body)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.horizontal, 4)
    }
}

/// One project: where it stands, what's next, payment, what GitHub and Claude say is happening, where it
/// came from, what came of it, its history. `open` opens another project over this one (iPad); without
/// it, lineage pushes the other project's page (iPhone).
struct CommandDetail: View {
    let project: RecordProject
    let all: [RecordProject]
    let open: ((String) -> Void)?
    @Environment(RegisterStore.self) private var register
    @Environment(\.openURL) private var openURL
    @Environment(\.horizontalSizeClass) private var size
    private var wide: Bool { size == .regular }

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
                            if let url = SafeLink.web(link.url) {
                                Button { openURL(url) } label: { Pill(text: "\(link.label) ↗", color: Ink.body) }
                                    .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .scrollIndicators(.hidden)
                // Public or not, the version, the site and the repo: the register's facts.
                let facts = register.facts(project)
                FactPills(facts: facts, hidingSite: (project.links ?? []).contains { $0.url == facts.site })
                if let summary = project.summary, !summary.isEmpty {
                    Text(summary)
                        .font(Face.style(.body))
                        .foregroundStyle(Ink.body)
                }

                // In columns across the screen on iPad; one under another on the phone.
                if wide {
                    CardColumns { sections(facts, parent: parent, children: children) }
                } else {
                    sections(facts, parent: parent, children: children)
                }
            }
            .page(width: wide ? Wide.full : Wide.column)
        }
        .scrollIndicators(.hidden)
        .background(Ink.ground)
        .navigationBarTitleDisplayMode(.inline)
    }

    /// A heading and its card, which stay together when the page is in columns.
    private func block(@ViewBuilder _ content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: wide ? 8 : 18, content: content)
    }

    @ViewBuilder
    private func sections(_ facts: ProjectFacts, parent: RecordProject?, children: [RecordProject]) -> some View {
                // Side by side where there's room; stacked where there isn't.
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .top, spacing: 12) { standing.frame(minWidth: 260); payment.frame(minWidth: 200) }
                    VStack(alignment: .leading, spacing: 12) { standing; payment }
                }

                if let out = project.versions?.filter({ !($0.platform ?? "").isEmpty }), !out.isEmpty {
                    block {
                        SectionHeader(title: "Out now")
                        Card {
                            VStack(alignment: .leading, spacing: 10) {
                                ForEach(Array(out.enumerated()), id: \.offset) { _, one in
                                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                                        VStack(alignment: .leading, spacing: 2) {
                                            Text(one.platform ?? "").font(Face.style(.body, .semibold)).foregroundStyle(Ink.head)
                                            if let note = one.note, !note.isEmpty {
                                                Text(note).font(Face.style(.caption)).foregroundStyle(Ink.muted)
                                            }
                                        }
                                        Spacer(minLength: 8)
                                        VStack(alignment: .trailing, spacing: 2) {
                                            Text(one.version ?? "").monospacedDigit().foregroundStyle(Ink.body)
                                            if let day = one.date.flatMap(Records.day) {
                                                Text(day.formatted(.dateTime.day().month(.abbreviated))).font(Face.style(.caption)).foregroundStyle(Ink.muted)
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                if let frames = project.live?.frames {
                    block { versions(frames) }
                }

                VStack(alignment: .leading, spacing: 18) { ProjectRegister(facts: facts) }

                if let live = project.live {
                    block { activity(live) }
                }

                if let milestones = project.live?.milestones, !milestones.isEmpty {
                    block {
                    SectionHeader(title: "Milestones")
                    Card {
                        VStack(alignment: .leading, spacing: 12) {
                            ForEach(Array(milestones.prefix(12).enumerated()), id: \.offset) { _, moment in
                                dated(moment.date, word: moment.type, moment.text ?? "")
                            }
                        }
                    }
                    }
                }

                if parent != nil || !children.isEmpty {
                    block {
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
                }

                let within = Records.within(project, in: all)
                if !within.isEmpty {
                    block {
                    SectionHeader(title: "Inside", trailing: "\(within.count)")
                    Card {
                        VStack(alignment: .leading, spacing: 14) {
                            Text(Records.tally(within))
                                .font(Face.style(.caption))
                                .foregroundStyle(Ink.muted)
                            ForEach(within) { insideRow($0) }
                        }
                    }
                    }
                }

                if let history = project.history, !history.isEmpty {
                    block {
                    SectionHeader(title: "History")
                    Card {
                        VStack(alignment: .leading, spacing: 12) {
                            ForEach(Array(history.reversed().enumerated()), id: \.offset) { _, event in
                                dated(event.date, word: event.type, event.event)
                            }
                        }
                    }
                    }
                }

                if let repos = project.repos, !repos.isEmpty {
                    block {
                    SectionHeader(title: "Code")
                    Text(repos.joined(separator: "  ·  "))
                        .font(Face.style(.footnote))
                        .foregroundStyle(Ink.muted)
                    }
                }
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

    /// Every time frame side by side: versions, and how many were made with Claude. The same numbers as
    /// the site and the Mac, worked out once on the server.
    @ViewBuilder
    private func versions(_ frames: RecordFrames) -> some View {
        SectionHeader(title: "Versions")
        Card {
            VStack(alignment: .leading, spacing: 10) {
                Grid(alignment: .leading, horizontalSpacing: 8, verticalSpacing: 2) {
                    GridRow {
                        ForEach(RecordFrame.allCases) { frame in
                            Text(frame.title)
                                .font(Face.style(.caption))
                                .foregroundStyle(Ink.muted)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                        }
                    }
                    GridRow {
                        ForEach(RecordFrame.allCases) { frame in
                            Text("\(frames[frame].n)")
                                .figure(20, value: Double(frames[frame].n))
                                .foregroundStyle(Ink.head)
                        }
                    }
                    GridRow {
                        ForEach(RecordFrame.allCases) { frame in
                            Text(frames[frame].c > 0 ? "\(frames[frame].c) Claude" : " ")
                                .font(Face.style(.caption))
                                .foregroundStyle(Ink.muted)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                    }
                }
                if let first = frames.first {
                    Text("First version \(ChronologyLine.date(first))")
                        .font(Face.style(.caption))
                        .foregroundStyle(Ink.muted)
                }
            }
        }
    }

    /// A dated line: the day, what kind of event it was in its colour, then what happened.
    private func dated(_ date: String, word type: String?, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(date)
                .font(Face.style(.caption, .semibold))
                .monospacedDigit()
                .foregroundStyle(Ink.muted)
                .frame(width: 84, alignment: .leading)
            VStack(alignment: .leading, spacing: 2) {
                let word = MomentKind.word(type)
                if !word.isEmpty {
                    Text(word)
                        .font(Face.style(.caption, .semibold))
                        .foregroundStyle(MomentKind.colour(type))
                }
                Text(text)
                    .font(Face.style(.subheadline))
                    .foregroundStyle(Ink.body)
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

    /// One thing inside this project: its name opens its own page, the button opens the thing itself.
    private func insideRow(_ other: RecordProject) -> some View {
        let status = RecordStatus(rawValue: other.status ?? "") ?? .paused
        let label = VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 8) {
                Circle().fill(status.colour).frame(width: 8, height: 8)
                    .accessibilityLabel(status == .archived ? "Removed" : status.title)
                Text(other.name)
                    .font(Face.style(.subheadline, .semibold))
                    .foregroundStyle(Ink.head)
                    .multilineTextAlignment(.leading)
            }
            if let stage = other.stage, !stage.isEmpty {
                Text(stage)
                    .font(Face.style(.caption))
                    .foregroundStyle(Ink.muted)
                    .lineLimit(1)
                    .padding(.leading, 16)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
        return HStack(spacing: 10) {
            if let open {
                Button { open(other.id) } label: { label }.buttonStyle(.plain)
            } else {
                NavigationLink { CommandDetail(project: other, all: all, open: nil) } label: { label }.buttonStyle(.plain)
            }
            if status != .archived, let url = (other.links ?? []).first.flatMap({ SafeLink.web($0.url) }) {
                Button { openURL(url) } label: { Pill(text: "Open ↗", color: Ink.body) }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Open \(other.name)")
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
            NavigationLink { CommandDetail(project: other, all: all, open: nil) } label: { label }
                .buttonStyle(.plain)
        }
    }
}

private extension String {
    func ifEmpty(_ other: String) -> String { isEmpty ? other : self }
}
