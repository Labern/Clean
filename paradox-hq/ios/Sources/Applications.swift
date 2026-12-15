import SwiftUI

// What people send from the hiring page: each application with a state the owner moves and notes they
// keep. The same rows as the site (`dash/CONTRACT.md`, Applications; `dash/site/js/applications.js`).
//
// These are other people's words and addresses, so they are never written to this device: they are read
// from the server while the app is open and let go at sign-out. The one thing kept here is what the owner
// changed and the server hasn't taken yet (a state, a note), sealed, so closing the app offline loses nothing. Only the owner has any; the database
// gives nobody else a row, and lets nobody change what a person wrote.

nonisolated enum ApplicationState: String, CaseIterable, Identifiable, Sendable {
    case new, reading, shortlist, interview, offer, hired, declined
    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    var isOpen: Bool { self != .hired && self != .declined }
    var rank: Int { Self.allCases.firstIndex(of: self) ?? 0 }
}

nonisolated struct Application: Identifiable, Equatable, Sendable {
    nonisolated struct Answer: Equatable, Sendable {
        var question: String
        var answer: String
    }
    var id: String
    var name: String
    var email: String
    var answers: [Answer]
    var source: String
    /// As the server has it, so a state this build has never heard of is shown, not lost.
    var status: String
    var notes: String
    var received: Date
    var updated: Date

    var state: ApplicationState? { ApplicationState(rawValue: status) }
    var title: String { name.isEmpty ? "No name given" : name }
    var statusTitle: String { state?.title ?? status.capitalized }

    init?(row: CloudRow) {
        guard let id = row["id"]?.string, !id.isEmpty else { return nil }
        self.id = id
        name = (row["name"]?.string ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        email = row["email"]?.string ?? ""
        status = row["status"]?.string ?? ApplicationState.new.rawValue
        source = row["source"]?.string ?? ""
        notes = row["notes"]?.string ?? ""
        received = row["received"]?.string.flatMap(CloudDate.read) ?? .distantPast
        updated = row["updated"]?.string.flatMap(CloudDate.read) ?? received
        answers = []
        if case .array(let list)? = row["answers"] {
            answers = list.compactMap { item in
                guard case .object(let parts) = item else { return nil }
                let asked = [parts["q"]?.string, parts["k"]?.string].compactMap { $0 }.first { !$0.isEmpty } ?? ""
                return Answer(question: asked, answer: parts["a"]?.string ?? "")
            }
        }
    }

    /// A reply by email, only to something that is one plain address: what a stranger typed can't add
    /// other people, a subject or a body to it.
    var mail: URL? {
        guard email.count <= 254, email.wholeMatch(of: /[^\s@<>"]+@[^\s@<>"]+\.[^\s@<>".]{2,}/) != nil,
              let safe = email.addingPercentEncoding(withAllowedCharacters: .alphanumerics.union(CharacterSet(charactersIn: "@.-_~")))
        else { return nil }
        return URL(string: "mailto:\(safe)")
    }

    /// The new ones first, then along the states; the latest first in each.
    static func sorted(_ all: [Application]) -> [Application] {
        all.sorted {
            let a = $0.state?.rank ?? 0, b = $1.state?.rank ?? 0
            if a != b { return a < b }
            return $0.received != $1.received ? $0.received > $1.received : $0.id < $1.id
        }
    }
}

extension CloudSync {
    /// Every application, nil for anyone but the owner.
    func applications() async throws -> [Application]? {
        guard available, signedIn, let api else { return nil }
        let rows = try await api.rows("profiles")
        guard let me = await api.account.userID?.lowercased(),
              let mine = rows.first(where: { $0["id"]?.string?.lowercased() == me }),
              mine["role"]?.string == "owner", (mine["status"]?.string ?? "active") == "active" else { return nil }
        return try await api.rows("applications").compactMap(Application.init(row:))
    }

    /// Only the state and the notes can be changed; the database refuses the rest.
    func change(application id: String, _ columns: CloudRow) async throws {
        guard available, signedIn, let api else { throw CloudError(code: 401, message: "Not signed in to the dashboard.") }
        try await api.change(id, to: columns.filter { ["status", "notes"].contains($0.key) }, in: "applications")
    }

    func remove(application id: String) async throws {
        guard available, signedIn, let api else { throw CloudError(code: 401, message: "Not signed in to the dashboard.") }
        try await api.remove([id], from: "applications")
    }
}

/// The applications, in memory only, but for the owner's own changes still to be sent: those are in a sealed file.
@MainActor @Observable final class ApplicationStore {
    static let notesLimit = 20_000

    private(set) var all: [Application] = []
    /// Signed in as the owner. Nobody else is shown that this exists.
    private(set) var owner = false
    private(set) var problem = ""
    @ObservationIgnored private var loading = false
    /// Changes the server has not taken yet, by application: they are shown, and sent again at the next read.
    @ObservationIgnored private(set) var unsent: [String: CloudRow] = [:] { didSet { if unsent != oldValue { write() } } }
    /// The sealed file has been read, or there was none. Until then nothing is written over it.
    @ObservationIgnored private var opened = false
    @ObservationIgnored private let file: URL
    @ObservationIgnored private let box: Strongbox
    /// Goes up at sign-out, so an answer already on its way is dropped when it lands.
    @ObservationIgnored private var visit = 0

    var fresh: Int { all.filter { $0.state == .new }.count }

    init(file: URL = .applicationSupportDirectory.appending(path: "applications.waiting"), box: Strongbox = .device) {
        self.file = file
        self.box = box
        if Launch.unlocked { all = Application.sorted(Application.samples); owner = true }
    }

    func refresh(cloud: CloudSync) async {
        guard !Launch.unlocked, !loading else { return }
        loading = true
        defer { loading = false }
        let visit = visit
        open()
        for id in unsent.keys { await send(id, cloud: cloud) }
        do {
            let read = try await cloud.applications()
            guard visit == self.visit else { return }
            owner = read != nil
            all = Self.merged(read ?? [], unsent)
            if unsent.isEmpty { problem = "" }
        } catch {
            // A failed read keeps what was there.
            guard visit == self.visit else { return }
            if owner { problem = "Couldn't reach the dashboard." }
        }
    }

    /// What the server hasn't taken, with anything from before the app was last closed.
    var waitingToSend: [String: CloudRow] { open(); return unsent }

    /// Reads what was waiting when the app was last closed. The file can't be read while the device is locked:
    /// then it is tried again at the next use.
    private func open() {
        guard !opened, !Launch.unlocked else { return }
        guard FileManager.default.fileExists(atPath: file.path(percentEncoded: false)) else { opened = true; return }
        guard let data = try? Data(contentsOf: file) else { return }
        opened = true
        guard let plain = box.unseal(data), let kept = try? JSONDecoder().decode([String: CloudRow].self, from: plain) else { return }
        unsent = kept.merging(unsent) { old, new in old.merging(new) { $1 } }
    }

    private func write() {
        guard opened, !Launch.unlocked else { return }
        if unsent.isEmpty {
            try? FileManager.default.removeItem(at: file)
        } else if let plain = try? JSONEncoder().encode(unsent), let sealed = box.seal(plain) {
            try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? sealed.write(to: file, options: [.atomic, .completeFileProtection])
        }
    }

    /// Changes kept at a sign-out because the server hadn't taken them.
    func putBack(_ waiting: [String: CloudRow]) {
        open()
        for (id, columns) in waiting { unsent[id, default: [:]].merge(columns) { mine, _ in mine } }
    }

    /// Signed out: nothing of anyone's stays.
    func clear() {
        guard !Launch.unlocked else { return }
        visit += 1
        all = []
        owner = false
        unsent = [:]
        try? FileManager.default.removeItem(at: file)
        opened = true
        problem = ""
    }

    func move(_ id: String, to state: ApplicationState, cloud: CloudSync) {
        change(id, ["status": .string(state.rawValue)], cloud: cloud)
    }

    func note(_ id: String, _ text: String, cloud: CloudSync) {
        // Gone, or signed out with the page open: there is nothing to write to.
        guard let application = all.first(where: { $0.id == id }), application.notes != text else { return }
        change(id, ["notes": .string(String(text.unicodeScalars.prefix(Self.notesLimit)))], cloud: cloud)
    }

    func delete(_ id: String, cloud: CloudSync) async -> Bool {
        do {
            if !Launch.unlocked { try await cloud.remove(application: id) }
            all.removeAll { $0.id == id }
            unsent[id] = nil
            return true
        } catch {
            problem = "Couldn't delete it. Try again when you're online."
            return false
        }
    }

    private func change(_ id: String, _ columns: CloudRow, cloud: CloudSync) {
        open()
        unsent[id, default: [:]].merge(columns) { $1 }
        all = Self.merged(all, unsent)
        guard !Launch.unlocked else { unsent = [:]; return }
        Task { await send(id, cloud: cloud) }
    }

    private func send(_ id: String, cloud: CloudSync) async {
        guard let columns = unsent[id] else { return }
        let visit = visit
        do {
            try await cloud.change(application: id, columns)
            guard visit == self.visit else { return }
            // Changed again while it was on its way: that part goes next time.
            unsent[id] = unsent[id]?.filter { columns[$0.key] != $0.value }
            if unsent[id]?.isEmpty == true { unsent[id] = nil }
            if unsent.isEmpty { problem = "" }
        } catch {
            guard visit == self.visit else { return }
            problem = "Not saved yet. It goes as soon as the dashboard answers."
        }
    }

    /// The server's rows with what is still to be sent laid over them.
    nonisolated static func merged(_ rows: [Application], _ unsent: [String: CloudRow]) -> [Application] {
        Application.sorted(rows.map { row in
            guard let mine = unsent[row.id] else { return row }
            var row = row
            if let status = mine["status"]?.string { row.status = status }
            if let notes = mine["notes"]?.string { row.notes = notes }
            return row
        })
    }
}

// MARK: - Showing them

extension Application {
    var colour: Color {
        switch state {
        case .new: Ink.violet
        case .shortlist, .interview, .offer, .hired: Ink.ok
        case .declined: Ink.hazard
        case .reading, nil: Ink.muted
        }
    }
}

/// The Work tab's card: the new ones first. Not there at all for anyone but the owner.
struct ApplicationsCard: View {
    @Environment(ApplicationStore.self) private var store
    @State private var all = false
    @State private var open: Application? = nil
    private let few = 5

    var body: some View {
        if store.owner {
            let live = store.all.filter { $0.state?.isOpen ?? true }
            let shown = all ? store.all : Array(live.prefix(few))
            VStack(alignment: .leading, spacing: 8) {
                SectionHeader(title: "Applications", trailing: store.fresh > 0 ? "\(store.fresh) new" : store.all.isEmpty ? "" : "\(store.all.count)")
                Card(padding: 0) {
                    VStack(alignment: .leading, spacing: 0) {
                        if shown.isEmpty {
                            Text(store.all.isEmpty ? "None yet. What people send from the hiring page arrives here." : "None open.")
                                .font(Face.style(.subheadline))
                                .foregroundStyle(Ink.muted)
                                .padding(14)
                        }
                        ForEach(Array(shown.enumerated()), id: \.element.id) { index, application in
                            if index > 0 { Hairline() }
                            row(application)
                        }
                        if all || store.all.count > shown.count {
                            Hairline()
                            Button { withAnimation(.snappy) { all.toggle() } } label: {
                                Text(all ? "Show fewer" : "All \(store.all.count)")
                                    .font(Face.style(.subheadline))
                                    .foregroundStyle(Ink.muted)
                                    .frame(maxWidth: .infinity, minHeight: 44)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .sensoryFeedback(.selection, trigger: all)
                        }
                    }
                }
                if !store.problem.isEmpty {
                    Text(store.problem)
                        .font(Face.style(.caption))
                        .foregroundStyle(Ink.amber)
                        .padding(.horizontal, 4)
                }
            }
            .sheet(item: $open) { ApplicationSheet(id: $0.id) }
            .onAppear { if Launch.screen == "application" { open = store.all.first } }
        }
    }

    private func row(_ application: Application) -> some View {
        Button { open = application } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(application.title)
                        .foregroundStyle(Ink.head)
                        .lineLimit(1)
                    Text([application.received.formatted(.relative(presentation: .named)), application.email].filter { !$0.isEmpty }.joined(separator: " · "))
                        .font(Face.style(.caption))
                        .foregroundStyle(Ink.muted)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                Pill(text: application.statusTitle, color: application.colour)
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

/// One application in full: where it is, the owner's notes, and everything the person wrote, as text.
struct ApplicationSheet: View {
    let id: String
    @Environment(ApplicationStore.self) private var store
    @Environment(CloudSync.self) private var cloud
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var phase
    @State private var notes: String? = nil
    @State private var deleting = false

    var body: some View {
        NavigationStack {
            Group {
                if let application = store.all.first(where: { $0.id == id }) {
                    form(application)
                } else {
                    Text("This application has gone.")
                        .foregroundStyle(Ink.muted)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .background(Ink.ground)
            .navigationTitle("Application")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .presentationDetents([.large])
        .onDisappear(perform: keep)
        .onChange(of: phase) { if phase != .active { keep() } }
    }

    private func keep() {
        if let notes { store.note(id, notes, cloud: cloud) }
    }

    private func form(_ application: Application) -> some View {
        Form {
            Section {
                VStack(alignment: .leading, spacing: 4) {
                    Text(application.title)
                        .font(Face.style(.title2, .semibold))
                        .foregroundStyle(Ink.head)
                    Text(Self.sent(application))
                        .font(Face.style(.caption))
                        .foregroundStyle(Ink.muted)
                }
                if let mail = application.mail {
                    Button { openURL(mail) } label: { Label("Reply to \(application.email)", systemImage: "envelope") }
                } else if !application.email.isEmpty {
                    Text(application.email).foregroundStyle(Ink.body).textSelection(.enabled)
                }
                Picker("Where it is", selection: Binding(get: { application.state }, set: { state in
                    if let state { store.move(id, to: state, cloud: cloud) }
                })) {
                    if application.state == nil { Text(application.statusTitle).tag(ApplicationState?.none) }
                    ForEach(ApplicationState.allCases) { Text($0.title).tag(ApplicationState?.some($0)) }
                }
                .pickerStyle(.menu)
                .sensoryFeedback(.selection, trigger: application.status)
            }
            Section("Your notes") {
                TextField("Only you see these", text: Binding(get: { notes ?? application.notes }, set: { notes = $0 }), axis: .vertical)
                    .lineLimit(3...)
            }
            Section("What they wrote") {
                ForEach(Array(application.answers.enumerated()), id: \.offset) { _, item in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(item.question)
                            .font(Face.style(.footnote))
                            .foregroundStyle(Ink.muted)
                        Text(item.answer.isEmpty ? "No answer" : item.answer)
                            .foregroundStyle(item.answer.isEmpty ? Ink.idle : Ink.body)
                            .textSelection(.enabled)
                    }
                    .padding(.vertical, 2)
                }
                if application.answers.isEmpty { Text("Nothing was filled in.").foregroundStyle(Ink.muted) }
            }
            Section {
                Button("Delete", role: .destructive) { deleting = true }
            } footer: {
                if !store.problem.isEmpty { Text(store.problem).foregroundStyle(Ink.amber) }
            }
        }
        .scrollContentBackground(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .confirmationDialog("Delete this application for good?", isPresented: $deleting, titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                Task {
                    guard await store.delete(id, cloud: cloud) else { return }
                    notes = nil
                    dismiss()
                }
            }
        }
    }

    static func sent(_ application: Application) -> String {
        var words = ["Sent \(application.received.formatted(.dateTime.day().month(.abbreviated).year()))"]
        if application.updated.timeIntervalSince(application.received) > 1 {
            words.append("sent again \(application.updated.formatted(.relative(presentation: .named)))")
        }
        if !application.source.isEmpty { words.append("from \(application.source)") }
        return words.joined(separator: " · ")
    }
}

extension Application {
    /// Made-up people for the screenshots; never shown on a real device.
    static var samples: [Application] {
        func row(_ id: String, _ name: String, _ email: String, _ status: String, _ days: Double, _ answer: String) -> CloudRow {
            ["id": .string(id), "name": .string(name), "email": .string(email), "status": .string(status), "source": .string("Example page"),
             "received": .string(CloudDate.write(.now.addingTimeInterval(-days * 86_400))),
             "answers": .array([.object(["k": .string("what"), "q": .string("What do you make?"), "a": .string(answer)]),
                                .object(["k": .string("why"), "q": .string("Why here?"), "a": .string("An example answer, long enough to run onto a second line.")])])]
        }
        return [row("a1", "Example Person", "person@example.com", "new", 0.1, "Example work."),
                row("a2", "", "", "new", 1.2, "No name was given on this one."),
                row("a3", "Another Example", "another@example.com", "interview", 4, "More example work."),
                row("a4", "Example Declined", "", "declined", 9, "")].compactMap(Application.init(row:))
    }
}
