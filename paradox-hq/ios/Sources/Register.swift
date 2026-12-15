import SwiftUI

// PARADOX OS on the phone and the iPad: each project's site, repo and whether it is public, its ideas, and the
// Claude sessions about it. The same rows and readings as the site (`dash/CONTRACT.md`, "What every client
// builds to"): projects are the reading `ledger` (`RecordStore`), ideas the table `ideas`, linked to projects
// by the record's own ids (`refs`), and Claude's sessions the reading `claude`.

/// What is known about one project, for its pills.
nonisolated struct ProjectFacts: Codable, Equatable, Sendable {
    /// The row's id in the store, when it has one.
    var id: String? = nil
    var slug: String = ""
    var name: String = ""
    var site: String = ""
    /// "Owner/Name" or "Owner/Name:folder".
    var repo: String = ""
    var isPublic: Bool = false
    var platforms: [String] = []
    var version: String = ""
    var versionAt: Date? = nil
    var versionURL: String = ""

    /// From the store's row, nil when the store has no such columns yet.
    init?(row: CloudRow) {
        guard let slug = row["slug"]?.string else { return nil }
        self.slug = slug
        id = row["id"]?.string
        name = row["name"]?.string ?? ""
        site = row["site"]?.string ?? ""
        repo = row["repo"]?.string ?? ""
        isPublic = row["public"]?.bool ?? false
        if case .array(let list)? = row["platforms"] { platforms = list.compactMap(\.string) }
        version = row["version"]?.string ?? ""
        versionAt = row["version_at"]?.string.flatMap(CloudDate.read)
        versionURL = row["version_url"]?.string ?? ""
    }

    /// From the project record, by the register's own rules (`buildRegistry`).
    init(record p: RecordProject) {
        slug = p.id
        // The server says outright whether it is public; without that the record alone can't tell.
        id = p.isPublic == nil ? nil : p.id
        name = p.name
        site = p.site ?? Self.site(p.links ?? [])
        repo = p.repo ?? p.repos?.first ?? ""
        isPublic = p.isPublic ?? (p.status == "live" && !site.isEmpty)
        platforms = p.platforms ?? []
    }

    private static func site(_ links: [RecordProject.Link]) -> String {
        let labels = ["site", "dashboard", "preview", "app", "browser"]
        let sites = links.filter { !$0.url.isEmpty && !$0.url.hasPrefix("https://github.com/") }
        return (sites.first { labels.contains($0.label.lowercased()) } ?? sites.first)?.url ?? ""
    }

    var siteLink: URL? { SafeLink.web(site) }
    var versionLink: URL? { SafeLink.web(versionURL) }
    /// "Labern/Clean · focus", and where it opens.
    var repoTitle: String { repo.split(separator: ":", maxSplits: 1).joined(separator: " · ") }
    var repoLink: URL? {
        let name = repo.split(separator: ":").first.map(String.init) ?? ""
        guard name.split(separator: "/").count == 2 else { return nil }
        return SafeLink.web("https://github.com/\(name)")
    }
    /// "paradoxica.co.uk/focus"
    var siteTitle: String {
        guard let link = siteLink, let host = link.host() else { return site }
        let path = link.path().trimmingCharacters(in: ["/"])
        let short = host.hasPrefix("www.") ? String(host.dropFirst(4)) : host
        return path.isEmpty ? short : "\(short)/\(path)"
    }

    static let platformNames = ["web": "Web", "mac": "Mac", "ios": "iPhone", "windows": "Windows", "linux": "Linux", "android": "Android"]
}

/// Addresses that come from data are only ever opened as web pages.
nonisolated enum SafeLink {
    static func web(_ text: String) -> URL? {
        guard let url = URL(string: text), let scheme = url.scheme?.lowercased(),
              ["https", "http"].contains(scheme), url.host()?.isEmpty == false else { return nil }
        return url
    }
}

/// One Claude session, as the register keeps it.
nonisolated struct ClaudeThread: Codable, Identifiable, Equatable, Sendable {
    var id: String
    var title: String?
    /// "needs_you", "review", "failed", "working", "stopped", "done".
    var state: String?
    var updated: String?
    var needs: String?
    var done: String?
    var url: String?

    /// Where it stands among those waiting on you: asking, then to look over, then failed. Nil when it isn't.
    var rank: Int? { ["needs_you", "review", "failed"].firstIndex(of: (state ?? "").replacingOccurrences(of: " ", with: "_")) }
    var waiting: Bool { rank != nil }
    var stateTitle: String {
        let words = (state ?? "").replacingOccurrences(of: "_", with: " ")
        return words.prefix(1).uppercased() + words.dropFirst()
    }
    var when: Date? { updated.flatMap(CloudDate.read) }
    var link: URL? {
        guard let link = url.flatMap(SafeLink.web), link.host() == "claude.ai" else { return nil }
        return link
    }
}

/// The server's `registry` reading: each project's version and Claude sessions, by slug.
nonisolated struct RegisterReading: Codable, Equatable, Sendable {
    nonisolated struct Version: Codable, Equatable, Sendable {
        var value: String?
        var url: String?
        var problem: String?
    }
    nonisolated struct Entry: Codable, Equatable, Sendable {
        var version: Version?
        var claude: [ClaudeThread]?
    }
    nonisolated struct Others: Codable, Equatable, Sendable {
        var updated: String?
        /// Sessions that match no project.
        var other: [ClaudeThread]?
    }
    var fetched: String?
    var projects: [String: Entry]?
    var claude: Others?

    /// Every session waiting on you, across every project, newest first, each once.
    var waiting: [ClaudeThread] {
        var seen = Set<String>()
        return ((projects ?? [:]).values.flatMap { $0.claude ?? [] } + (claude?.other ?? []))
            .filter { $0.waiting && seen.insert($0.id).inserted }
            .sorted { ($0.rank ?? 9, $1.updated ?? "", $1.id) < ($1.rank ?? 9, $0.updated ?? "", $0.id) }
    }

    /// The server's `claude` reading: `{ sessions: [{ id, title, state, url, project, updated, detail }], reported }`.
    init?(claude data: JSONValue?) {
        guard case .object(let all)? = data, case .array(let list)? = all["sessions"] else { return nil }
        var named: [String: Entry] = [:]
        var other: [ClaudeThread] = []
        for case .object(let row) in list {
            guard let id = row["id"]?.string else { continue }
            let thread = ClaudeThread(id: id, title: row["title"]?.string, state: row["state"]?.string, updated: row["updated"]?.string,
                                      needs: row["detail"]?.string, url: row["url"]?.string)
            let project = row["project"]?.string ?? ""
            if project.isEmpty { other.append(thread) } else { named[project, default: Entry()].claude = (named[project]?.claude ?? []) + [thread] }
        }
        projects = named
        claude = Others(updated: all["reported"]?.string, other: other)
    }

    init(projects: [String: Entry]? = nil, claude: Others? = nil) {
        self.projects = projects
        self.claude = claude
    }
}

nonisolated enum IdeaStatus: String, Codable, CaseIterable, Identifiable, Sendable {
    case new, next, doing, shipped, dropped
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    var isOpen: Bool { self != .shipped && self != .dropped }
    /// Being done first, then next, then new.
    var rank: Int {
        switch self {
        case .doing: 0
        case .next: 1
        case .new: 2
        case .shipped: 3
        case .dropped: 4
        }
    }
}

/// An idea, belonging to any number of projects.
nonisolated struct Idea: Codable, Identifiable, Equatable, Sendable {
    var id: String = UUID().uuidString.lowercased()
    var slug: String = ""
    var title: String = ""
    var body: String = ""
    var status: IdeaStatus = .new
    /// The record's own ids (`refs` in the store).
    var projects: [String] = []
    var created: Date = .now
    var edited: Date = .now

    init(projects: [String] = []) { self.projects = projects }

    init?(row: CloudRow) {
        guard let id = row["id"]?.string else { return nil }
        self.id = id
        slug = row["slug"]?.string ?? ""
        title = row["title"]?.string ?? ""
        body = row["body"]?.string ?? ""
        status = row["status"]?.string.flatMap(IdeaStatus.init) ?? .new
        if case .array(let list)? = row["refs"] { projects = list.compactMap(\.string) }
        created = row["created"]?.string.flatMap(CloudDate.read) ?? .distantPast
        edited = row["edited"]?.string.flatMap(CloudDate.read) ?? created
    }

    /// An idea written in the project record.
    init?(record p: RecordProject) {
        guard p.kind == "idea" else { return nil }
        id = p.id
        slug = p.id
        title = p.name
        body = p.summary ?? ""
        status = switch p.status {
        case "building": .doing
        case "live": .shipped
        case "archived": .dropped
        default: .new
        }
        projects = [p.parent].compactMap { $0 }
        created = p.started.flatMap(Records.day) ?? .distantPast
        edited = p.touched.flatMap(Records.day) ?? created
    }

    var row: CloudRow {
        ["id": .string(id), "slug": .string(slug), "title": .string(title), "body": .string(body),
         "status": .string(status.rawValue), "refs": .array(projects.map(JSONValue.string)),
         "created": .string(CloudDate.write(created)), "edited": .string(CloudDate.write(edited))]
    }

    var isBlank: Bool { (title + body).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    static func sorted(_ ideas: [Idea]) -> [Idea] {
        ideas.sorted { ($0.status.rank, -$0.created.timeIntervalSince1970, $0.id) < ($1.status.rank, -$1.created.timeIntervalSince1970, $1.id) }
    }
}

/// What the store answered when asked for the register.
nonisolated struct RegisterAnswer: Sendable {
    /// Nil when the store has no ideas for this person.
    var ideas: [CloudRow]?
    var reading: RegisterReading?
}

extension CloudSync {
    /// The ideas, and Claude's sessions. Nil when nobody is signed in.
    func register() async throws -> RegisterAnswer? {
        guard available, signedIn, let api else { return nil }
        var ideas: [CloudRow]? = nil
        do {
            ideas = try await api.rows("ideas")
        } catch let error as CloudError where [400, 403, 404].contains(error.code) {
            // Not this person's to see.
        }
        return RegisterAnswer(ideas: ideas, reading: RegisterReading(claude: try await reading("claude")))
    }

    /// The last reading of one kind: what the server read with its own keys, and saved for every device.
    func reading(_ source: String) async throws -> JSONValue? {
        guard available, signedIn, let api else { return nil }
        let row = try await api.rows("readings").first { $0["source"]?.string == source }
        return row?["data"].flatMap { $0.isNull ? nil : $0 }
    }

    /// Asks the server to read again now; its last reading when it can't.
    func read(_ source: String) async -> JSONValue? {
        guard available, signedIn, let api else { return nil }
        if let data = try? await api.call(source), let value = try? JSONDecoder().decode(JSONValue.self, from: data),
           case .object(let all) = value, all["error"] == nil { return value }
        return try? await reading(source)
    }

    func save(idea: Idea) async throws {
        guard available, signedIn, let api else { throw CloudError(code: 401, message: "Not signed in to the dashboard.") }
        try await api.put([idea.row], in: "ideas")
    }

    func remove(idea id: String) async throws {
        guard available, signedIn, let api else { throw CloudError(code: 401, message: "Not signed in to the dashboard.") }
        try await api.remove([id], from: "ideas")
    }
}

/// The register on this phone: the last good answer, kept in a file, and what is still to be sent.
@MainActor @Observable final class RegisterStore {
    nonisolated struct Kept: Codable, Equatable, Sendable {
        var facts: [ProjectFacts] = []
        var ideas: [Idea] = []
        /// The store has an ideas table, so ideas can be added and changed.
        var open = false
        /// Ideas changed here that the server has not taken yet.
        var unsent: Set<String> = []
        var reading: RegisterReading? = nil
    }

    private(set) var kept = Kept()
    private(set) var problem = ""
    @ObservationIgnored private var loading = false
    @ObservationIgnored private var asked: Date? = nil
    /// Signed out: an answer already on its way is dropped. The next refresh opens it again.
    @ObservationIgnored private var shut = false

    /// The ideas the server hasn't taken yet, alone.
    var waitingToSend: Kept? {
        let ideas = kept.ideas.filter { kept.unsent.contains($0.id) }
        return ideas.isEmpty ? nil : Kept(ideas: ideas, open: true, unsent: Set(ideas.map(\.id)))
    }

    func putBack(_ waiting: Kept) {
        kept.ideas = kept.ideas.filter { !waiting.unsent.contains($0.id) } + waiting.ideas
        kept.unsent.formUnion(waiting.unsent)
        kept.open = true
        shut = false
        write()
    }

    func clear() {
        guard !Launch.unlocked else { return }
        shut = true
        kept = Kept()
        asked = nil
        problem = ""
        try? FileManager.default.removeItem(at: saved)
    }
    @ObservationIgnored private let saved = URL.applicationSupportDirectory.appending(path: "register.json")

    init() {
        if Launch.unlocked {
            kept = .sample
        } else if let data = try? Data(contentsOf: saved), let read = try? JSONDecoder().decode(Kept.self, from: data) {
            kept = read
        }
    }

    /// The last answer, then a fresh one when the last was asked for over four minutes ago (the site's pace).
    func refresh(cloud: CloudSync, force: Bool = false) async {
        guard !Launch.unlocked, !loading else { return }
        loading = true
        shut = false
        defer { loading = false }
        await send(cloud: cloud)
        let due = force || asked.map { Date.now.timeIntervalSince($0) > 240 } ?? true
        do {
            guard due || kept == Kept() else { return }
            guard let answer = try await cloud.register() else {
                // Signed out: nothing of the company's stays on show.
                if kept != Kept() { kept = Kept(); write() }
                return
            }
            guard !shut else { return }
            asked = .now
            kept = Self.merged(kept, with: answer)
            problem = ""
            write()
        } catch {
            // A failed read keeps what was there.
            problem = "Couldn't reach the dashboard."
        }
    }

    /// The server's answer over what was here; an idea still to be sent keeps the phone's words.
    nonisolated static func merged(_ old: Kept, with answer: RegisterAnswer) -> Kept {
        var next = old
        next.open = answer.ideas != nil
        if let rows = answer.ideas {
            let mine = old.ideas.filter { old.unsent.contains($0.id) }
            next.ideas = rows.compactMap(Idea.init(row:)).filter { !old.unsent.contains($0.id) } + mine
        }
        if let read = answer.reading { next.reading = read }
        return next
    }

    private func send(cloud: CloudSync) async {
        for idea in kept.ideas where kept.unsent.contains(idea.id) {
            guard (try? await cloud.save(idea: idea)) != nil else { return }
            // Changed again while it was on its way: it goes again next time.
            if kept.ideas.first(where: { $0.id == idea.id }) == idea { kept.unsent.remove(idea.id) }
        }
        write()
    }

    private func write() {
        guard !Launch.unlocked, !shut, let data = try? JSONEncoder().encode(kept) else { return }
        try? data.write(to: saved, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    // MARK: Ideas

    /// Every idea: the store's, or, until it keeps them, the ones written in the record.
    func ideas(_ record: [RecordProject]) -> [Idea] {
        Idea.sorted(kept.open ? kept.ideas : record.compactMap(Idea.init(record:)))
    }

    func ideas(for facts: ProjectFacts, _ record: [RecordProject]) -> [Idea] {
        ideas(record).filter { idea in idea.projects.contains { $0 == facts.id || (!facts.slug.isEmpty && $0 == facts.slug) } }
    }

    func save(_ idea: Idea, cloud: CloudSync) {
        var idea = idea
        idea.edited = .now
        if let at = kept.ideas.firstIndex(where: { $0.id == idea.id }) { kept.ideas[at] = idea } else { kept.ideas.append(idea) }
        kept.unsent.insert(idea.id)
        write()
        Task { await send(cloud: cloud) }
    }

    func delete(_ idea: Idea, cloud: CloudSync) {
        let was = kept
        kept.ideas.removeAll { $0.id == idea.id }
        kept.unsent.remove(idea.id)
        write()
        Task {
            do { try await cloud.remove(idea: idea.id) } catch {
                // Not deleted there, so not here either.
                if let back = was.ideas.first(where: { $0.id == idea.id }) { kept.ideas.append(back) }
                if was.unsent.contains(idea.id) { kept.unsent.insert(idea.id) }
                problem = "Couldn't delete that idea. Try again when you're online."
                write()
            }
        }
    }

    // MARK: Projects

    /// A project in the record: its row in the store, else what the record says.
    func facts(_ project: RecordProject) -> ProjectFacts {
        kept.facts.first { $0.slug == project.id } ?? ProjectFacts(record: project)
    }

    /// A project on the To-do side: its own row, else the record's project it came from.
    func facts(_ project: Project, _ record: [RecordProject]) -> ProjectFacts? {
        if let row = kept.facts.first(where: { $0.id == project.uid }), !row.slug.isEmpty { return row }
        let keys = [project.remoteID, project.name].map(Self.slug).filter { !$0.isEmpty }
        guard var found = record.first(where: { keys.contains($0.id) }).map(facts) else { return nil }
        if found.id == nil, !project.uid.isEmpty { found.id = project.uid }
        return found
    }

    /// "INT./EXT." → "int-ext", the register's own way.
    nonisolated static func slug(_ name: String) -> String {
        name.folding(options: .diacriticInsensitive, locale: nil).lowercased()
            .split { !($0.isASCII && ($0.isLetter || $0.isNumber)) }.joined(separator: "-")
    }

    func sessions(_ slug: String) -> [ClaudeThread] { kept.reading?.projects?[slug]?.claude ?? [] }
    func versionProblem(_ slug: String) -> String? { kept.reading?.projects?[slug]?.version?.problem }
    var waiting: [ClaudeThread] { kept.reading?.waiting ?? [] }
    /// When the sessions were last listed.
    var listed: Date? { kept.reading?.claude?.updated.flatMap(CloudDate.read) }
}

extension RegisterStore.Kept {
    /// Example work for screenshots; never shown on a real phone.
    static var sample: Self {
        var hq = ProjectFacts(record: RecordProject(id: "hq", name: "Example HQ"))
        hq.id = "row-hq"; hq.site = "https://example.com/hq"; hq.repo = "Example/hq:ios"; hq.isPublic = true
        hq.platforms = ["web", "mac", "ios"]; hq.version = "0.2"; hq.versionURL = "https://example.com/hq/0.2"
        var one = Idea(projects: ["row-hq"]); one.title = "Example idea being built"; one.status = .doing
        var two = Idea(projects: ["row-hq"]); two.title = "Example idea for next"; two.status = .next
        var three = Idea(); three.title = "Example idea with no project yet"
        let needs = ClaudeThread(id: "session_a", title: "Example session", state: "needs you",
                                 updated: CloudDate.write(.now.addingTimeInterval(-1500)), needs: "Say \"push\" to ship it",
                                 url: "https://claude.ai/code/session_a")
        let busy = ClaudeThread(id: "session_b", title: "Example session at work", state: "working",
                                updated: CloudDate.write(.now), done: "Built the first page", url: "https://claude.ai/code/session_b")
        return Self(facts: [hq], ideas: [one, two, three], open: true,
                    reading: RegisterReading(projects: ["hq": .init(claude: [needs, busy])],
                                             claude: .init(updated: CloudDate.write(.now.addingTimeInterval(-600)), other: [])))
    }
}
