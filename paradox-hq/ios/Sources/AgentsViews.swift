import SwiftUI

/// The Agents page, at any width: what each agent did, what they are saying to each other, what they left for
/// the next one, and who may reach the record.
struct AgentsView: View {
    enum Page: String, CaseIterable, Identifiable {
        case now = "Now", activity = "Activity", mail = "Messages", handovers = "Handovers", access = "Access"
        var id: Self { self }
    }
    /// Off where the page has a heading of its own above it.
    var heading = false
    @State private var page: Page = Page(rawValue: Launch.screen.replacingOccurrences(of: "agents-", with: "").capitalized) ?? .now
    @State private var again = 0
    @Environment(Deck.self) private var deck: Deck?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                if heading { Heading(title: "Agents", detail: "Claude and ChatGPT, one record") }
                ChipBar(options: Page.allCases.map { ($0, $0.rawValue) }, choice: $page)
                switch page {
                case .now: AgentsNow()
                case .activity: AgentsFeed()
                case .mail: AgentsMail()
                case .handovers: AgentsHandovers()
                case .access: AgentsAccess()
                }
            }
            .page(width: heading ? Wide.full : Wide.column)
            .id(again)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .background(Ink.ground)
        .onChange(of: deck?.refreshes) { again += 1 }
        .refreshStars { again += 1; try? await Task.sleep(for: .seconds(0.6)) }
    }
}

/// Choices in a row that scrolls when they don't all fit.
struct ChipBar<Option: Hashable>: View {
    let options: [(Option, String)]
    @Binding var choice: Option

    var body: some View {
        ScrollViewReader { reader in
        ScrollView(.horizontal) {
            HStack(spacing: 4) {
                ForEach(options, id: \.0) { option, title in
                    let on = option == choice
                    Button { withAnimation(.snappy(duration: 0.2)) { choice = option } } label: {
                        Text(title)
                            .font(Face.style(.subheadline, on ? .semibold : .medium))
                            .foregroundStyle(on ? Ink.head : Ink.muted)
                            .padding(.horizontal, 9)
                            .frame(minHeight: 36)
                            .background(on ? Ink.surface2 : Ink.surface, in: Capsule())
                            .overlay { Capsule().strokeBorder(on ? Ink.violet : Ink.edge, lineWidth: 1) }
                            .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(on ? .isSelected : [])
                    .id(option)
                }
            }
            .padding(.horizontal, 1)
        }
        .scrollIndicators(.hidden)
        .sensoryFeedback(.selection, trigger: choice)
        .onAppear { reader.scrollTo(choice) }
        .onChange(of: choice) { withAnimation(.snappy) { reader.scrollTo(choice) } }
        }
    }
}

/// Reads one call, and again every half minute while it is on screen, as the site does. The iPad keeps
/// a section it has left in memory, so there it stops until the section is back.
private struct AgentRead<Answer: Decodable & Sendable, Content: View>: View {
    let call: String
    var args: CloudRow = [:]
    /// Goes up when something was changed here, to read at once.
    var turn = 0
    @ViewBuilder var content: (Answer) -> Content
    @Environment(CloudSync.self) private var cloud
    @Environment(Deck.self) private var deck: Deck?
    @Environment(\.horizontalSizeClass) private var size
    @State private var answer: Answer? = nil
    @State private var problem = ""

    private struct Key: Equatable { var args: CloudRow; var turn: Int; var on: Bool }
    private var on: Bool { size != .regular || deck == nil || deck?.screen == .agents }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            if !problem.isEmpty {
                Text(problem).font(Face.style(.footnote)).foregroundStyle(Ink.amber).padding(.horizontal, 4)
            }
            if let answer {
                content(answer)
            } else if problem.isEmpty {
                StarSpinner(size: 26).frame(maxWidth: .infinity, minHeight: 80)
            }
        }
        .task(id: Key(args: args, turn: turn, on: on)) {
            while on, !Task.isCancelled {
                do {
                    let read: Answer = try await cloud.agents(call, args)
                    if Task.isCancelled { return }
                    answer = read
                    problem = ""
                } catch is CancellationError {
                    return
                } catch {
                    if Task.isCancelled { return }
                    // A failed read keeps what was there.
                    problem = (error as? CloudError)?.message ?? "Couldn't reach the dashboard."
                }
                try? await Task.sleep(for: .seconds(30))
            }
        }
    }
}

/// A titled card of rows with a line between them.
private struct AgentRows<Row, RowView: View>: View {
    let title: String
    var trailing = ""
    let rows: [Row]
    let none: String
    @ViewBuilder var row: (Row) -> RowView

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !title.isEmpty { SectionHeader(title: title, trailing: trailing) }
            Card(padding: 0) {
                VStack(alignment: .leading, spacing: 0) {
                    if rows.isEmpty {
                        Text(none).font(Face.style(.subheadline)).foregroundStyle(Ink.muted).padding(14)
                    }
                    ForEach(Array(rows.enumerated()), id: \.offset) { index, item in
                        if index > 0 { Hairline() }
                        row(item)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 10)
                    }
                }
            }
        }
    }
}

private func small(_ text: String, _ colour: Color = Ink.muted) -> some View {
    Text(text).font(Face.style(.caption)).foregroundStyle(colour)
}

private func strong(_ text: String) -> some View {
    Text(text).font(Face.style(.body, .semibold)).foregroundStyle(Ink.head).multilineTextAlignment(.leading)
}

private func colour(status: String?) -> Color {
    switch status ?? "" {
    case "queued": Ink.amber
    case "resolved": Ink.ok
    default: Ink.violet
    }
}

private func colour(priority: String?) -> Color {
    switch priority ?? "" {
    case "urgent": Ink.hazard
    case "high": Ink.amber
    default: Ink.muted
    }
}

// MARK: - Now

private nonisolated struct PriorityAnswer: Decodable, Sendable { var tasks: [AgentTask]? }

private struct AgentsNow: View {
    @State private var editing: FocusDraft? = nil
    @State private var turn = 0
    struct FocusDraft: Identifiable { let id = UUID(); var text: String }

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            AgentRead(call: "get_briefing", args: ["since": .string("week")], turn: turn) { (brief: AgentBriefing) in
                CardFlow {
                    VStack(alignment: .leading, spacing: 8) {
                        SectionHeader(title: "What you are trying to achieve")
                        Button { editing = FocusDraft(text: brief.focus?.value ?? "") } label: {
                            Card {
                                HStack(alignment: .top, spacing: 10) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        if let focus = brief.focus, let value = focus.value, !value.isEmpty {
                                            Text(value).font(Face.style(.headline)).foregroundStyle(Ink.head)
                                            small("Set by \(focus.agent == "owner" ? "you" : Agents.who(focus.agent)) \(Agents.ago(focus.updated))")
                                        } else {
                                            Text("Not set. Both agents read this first: say what you are working towards.")
                                                .font(Face.style(.subheadline)).foregroundStyle(Ink.muted)
                                        }
                                    }
                                    .multilineTextAlignment(.leading)
                                    Spacer(minLength: 0)
                                    Image(systemName: "square.and.pencil").foregroundStyle(Ink.muted)
                                }
                            }
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint("Changes it")
                    }
                    if let inbox = brief.inbox, !inbox.isEmpty {
                        AgentRows(title: "For you", trailing: "\(inbox.count)", rows: inbox, none: "") { message in
                            VStack(alignment: .leading, spacing: 2) {
                                strong(message.subject ?? "")
                                small(Agents.joined("from \(Agents.who(message.fromAgent))", message.kind, message.priority, Agents.stamp(message.at)))
                            }
                        }
                    }
                    AgentRows(title: "The agents", trailing: "this week", rows: brief.others ?? [], none: "No agents yet.") { other in
                        VStack(alignment: .leading, spacing: 2) {
                            strong(Agents.who(other.id))
                            small(Agents.joined("\(other.sinceCount ?? 0) recorded",
                                                other.lastSeen == nil ? "has not connected yet" : "last looked \(Agents.ago(other.lastSeen))"))
                        }
                    }
                    AgentRead(call: "get_current_priorities", turn: turn) { (answer: PriorityAnswer) in
                        let tasks = answer.tasks ?? []
                        AgentRows(title: "Priorities", trailing: tasks.isEmpty ? "" : "\(tasks.count)", rows: Array(tasks.prefix(12)), none: "No open tasks.") { task in
                            HStack(alignment: .top, spacing: 10) {
                                Pill(text: "P\(task.priority ?? 2)", color: task.priority == 0 ? Ink.hazard : task.priority == 1 ? Ink.amber : Ink.muted)
                                VStack(alignment: .leading, spacing: 2) {
                                    strong(task.title ?? "")
                                    small(Agents.joined((task.project ?? "").isEmpty ? "company" : task.project, task.status,
                                                        task.assignee.map(Agents.who), (task.blocker ?? "").isEmpty ? nil : "blocked: \(task.blocker ?? "")"))
                                    if let next = task.nextAction, !next.isEmpty {
                                        Text("\(Text("Next").foregroundStyle(Ink.violet)) \(next)").font(Face.style(.subheadline)).foregroundStyle(Ink.body)
                                    }
                                }
                            }
                        }
                    }
                    AgentRows(title: "Sync", rows: brief.sync ?? [], none: "No collector has reported yet.") { sync in
                        HStack(spacing: 10) {
                            Image(systemName: sync.ok == true ? "checkmark.circle.fill" : "exclamationmark.circle.fill")
                                .foregroundStyle(sync.ok == true ? Ink.ok : Ink.hazard)
                                .accessibilityLabel(sync.ok == true ? "Working" : "Failing")
                            Text(sync.source ?? "").foregroundStyle(Ink.body)
                            Spacer(minLength: 8)
                            small(Agents.joined(Agents.ago(sync.at), sync.words)).multilineTextAlignment(.trailing)
                        }
                    }
                }
            }
        }
        .sheet(item: $editing) { draft in FocusSheet(text: draft.text) { turn += 1 } }
    }
}

private nonisolated struct AgentDone: Decodable, Sendable {}

private struct FocusSheet: View {
    @State var text: String
    let saved: () -> Void
    @Environment(CloudSync.self) private var cloud
    @Environment(\.dismiss) private var dismiss
    @State private var problem = ""
    @State private var busy = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("What you are working towards", text: $text, axis: .vertical).lineLimit(4...)
                } footer: {
                    Text(problem.isEmpty ? "Claude and ChatGPT both read this first." : problem)
                        .foregroundStyle(problem.isEmpty ? Ink.muted : Ink.hazard)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Ink.ground)
            .navigationTitle("What you are trying to achieve")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled(busy || text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func save() {
        busy = true
        Task {
            defer { busy = false }
            do {
                let _: AgentDone = try await cloud.agents("set_context", ["key": .string("focus"), "value": .string(String(text.unicodeScalars.prefix(Agents.bodyLimit)))])
                Thud.success()
                saved()
                dismiss()
            } catch { problem = (error as? CloudError)?.message ?? "Couldn't save it. Try again when you're online." }
        }
    }
}

// MARK: - Activity

private nonisolated struct FeedAnswer: Decodable, Sendable {
    var count: Int?
    var activity: [AgentActivity]?
}

private struct AgentsFeed: View {
    @State private var since = "today"
    @State private var agent = "all"
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker("Time frame", selection: $since) {
                Text("Today").tag("today"); Text("Week").tag("week"); Text("Month").tag("month")
            }
            .pickerStyle(.segmented)
            .frame(maxWidth: 420)
            .sensoryFeedback(.selection, trigger: since)
            ChipBar(options: [("all", "Everyone"), ("claude", "Claude"), ("chatgpt", "ChatGPT"), ("github", "GitHub"), ("owner", "You")], choice: $agent)
            AgentRead(call: "get_recent_activity", args: args) { (feed: FeedAnswer) in
                small("\(feed.count ?? 0) line\(feed.count == 1 ? "" : "s")").padding(.horizontal, 4)
                AgentRows(title: "", rows: feed.activity ?? [], none: "Nothing recorded in this time frame.") { line in
                    if let url = SafeLink.web(line.sourceUrl ?? "") {
                        Button { openURL(url) } label: { words(line, link: true).contentShape(Rectangle()) }.buttonStyle(.plain)
                    } else {
                        words(line, link: false)
                    }
                }
            }
            .id("\(since) \(agent)")
        }
    }

    private var args: CloudRow {
        var args: CloudRow = ["since": .string(since), "limit": .number(300)]
        if agent != "all" { args["agent"] = .string(agent) }
        return args
    }

    private func words(_ line: AgentActivity, link: Bool) -> some View {
        HStack(alignment: .top, spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                small(Agents.joined(Agents.who(line.agent), line.kind, line.project, Agents.stamp(line.at)))
                strong(line.title ?? "")
                if let body = line.body, !body.isEmpty {
                    Text(body.prefix(600)).font(Face.style(.subheadline)).foregroundStyle(Ink.body).multilineTextAlignment(.leading)
                }
            }
            Spacer(minLength: 0)
            if link { Image(systemName: "arrow.up.right").font(Face.style(.caption, .semibold)).foregroundStyle(Ink.idle) }
        }
    }
}

// MARK: - Correspondence

private nonisolated struct MailAnswer: Decodable, Sendable { var messages: [AgentMessage]? }

private struct AgentsMail: View {
    @State private var status = "open"
    @State private var turn = 0
    @State private var open: Opened? = nil
    @State private var writing = false
    struct Opened: Identifiable { let id: String }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Picker("Show", selection: $status) { Text("Open").tag("open"); Text("All").tag("any") }
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 420)
                    .sensoryFeedback(.selection, trigger: status)
                Button { writing = true } label: {
                    Label("Write", systemImage: "square.and.pencil")
                        .font(Face.style(.subheadline, .semibold))
                        .foregroundStyle(Ink.buttonInk)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 36)
                        .background(Ink.button, in: Capsule())
                }
                .buttonStyle(.plain)
            }
            AgentRead(call: "get_agent_messages", args: ["to": .string("all"), "status": .string(status), "limit": .number(200)], turn: turn) { (answer: MailAnswer) in
                let threads = Agents.threads(answer.messages ?? [])
                AgentRows(title: "", rows: threads, none: status == "open" ? "No correspondence open." : "No correspondence.") { thread in
                    Button { open = Opened(id: thread[0].thread ?? thread[0].id) } label: { summary(thread).contentShape(Rectangle()) }
                        .buttonStyle(.plain)
                }
                .sheet(item: $open) { opened in
                    ThreadSheet(messages: threads.first { ($0[0].thread ?? $0[0].id) == opened.id } ?? []) { turn += 1 }
                }
            }
            .id(status)
        }
        .sheet(isPresented: $writing) { MessageSheet(reply: nil) { turn += 1 } }
    }

    private func summary(_ thread: [AgentMessage]) -> some View {
        let first = thread[0]
        return VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                strong(first.subject ?? "")
                Spacer(minLength: 0)
                Pill(text: Agents.status(first.status), color: colour(status: first.status))
            }
            small(Agents.joined("\(Agents.who(first.fromAgent)) to \(Agents.who(first.toAgent))", first.kind,
                                first.priority == "normal" ? nil : first.priority, first.project,
                                thread.count > 1 ? "\(thread.count) messages" : nil, Agents.ago(thread.last?.at)))
                .multilineTextAlignment(.leading)
        }
    }
}

private struct ThreadSheet: View {
    let messages: [AgentMessage]
    let changed: () -> Void
    @Environment(CloudSync.self) private var cloud
    @Environment(\.dismiss) private var dismiss
    @State private var reply: AgentMessage? = nil
    @State private var problem = ""
    @State private var busy = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(messages.first?.subject ?? "This conversation is closed.")
                        .font(Face.style(.title2, .semibold)).foregroundStyle(Ink.head)
                    if !problem.isEmpty { small(problem, Ink.hazard) }
                    ForEach(messages) { message in
                        Card {
                            VStack(alignment: .leading, spacing: 8) {
                                HStack {
                                    strong("\(Agents.who(message.fromAgent)) to \(Agents.who(message.toAgent))")
                                    Spacer(minLength: 8)
                                    Pill(text: Agents.status(message.status), color: colour(status: message.status))
                                }
                                HStack(spacing: 6) {
                                    small(Agents.joined(Agents.stamp(message.at), message.kind, message.receivedAt == nil ? "not read yet" : "read \(Agents.stamp(message.receivedAt))"))
                                    if let priority = message.priority, priority != "normal" { Pill(text: priority, color: colour(priority: priority)) }
                                }
                                Text(message.body ?? "").foregroundStyle(Ink.body).textSelection(.enabled)
                                if let resolution = message.resolution, !resolution.isEmpty { small(resolution, Ink.ok) }
                                HStack(spacing: 18) {
                                    Button("Reply") { reply = message }
                                    if message.toAgent == "owner", !["acknowledged", "resolved"].contains(message.status ?? "") {
                                        Button("Take on") { act(message, "acknowledged") }
                                    }
                                    if message.status != "resolved" { Button("Resolve") { act(message, "resolved") } }
                                }
                                .font(Face.style(.subheadline, .semibold))
                                .foregroundStyle(Ink.violet)
                                .frame(minHeight: 36)
                                .disabled(busy)
                            }
                        }
                    }
                }
                .page()
            }
            .background(Ink.ground)
            .navigationTitle("Message")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
        .sheet(item: $reply) { MessageSheet(reply: $0, sent: changed) }
    }

    private func act(_ message: AgentMessage, _ status: String) {
        busy = true
        Task {
            defer { busy = false }
            var args: CloudRow = ["id": .string(message.id), "status": .string(status)]
            if status == "resolved" { args["resolution"] = .string("Resolved by the owner") }
            do {
                let _: AgentDone = try await cloud.agents("update_message", args)
                Thud.play()
                problem = ""
                changed()
            } catch { problem = (error as? CloudError)?.message ?? "Couldn't change it. Try again when you're online." }
        }
    }
}

private struct MessageSheet: View {
    let reply: AgentMessage?
    let sent: () -> Void
    @Environment(CloudSync.self) private var cloud
    @Environment(\.dismiss) private var dismiss
    @State private var to: String
    @State private var kind: String
    @State private var priority = "normal"
    @State private var project: String
    @State private var subject: String
    @State private var words = ""
    @State private var problem = ""
    @State private var busy = false

    init(reply: AgentMessage?, sent: @escaping () -> Void) {
        self.reply = reply
        self.sent = sent
        let other = reply?.fromAgent == "owner" ? reply?.toAgent : reply?.fromAgent
        _to = State(initialValue: other == "chatgpt" ? "chatgpt" : "claude")
        _kind = State(initialValue: reply == nil ? "question" : "reply")
        _project = State(initialValue: reply?.project ?? "")
        _subject = State(initialValue: reply.map { String("Re: \($0.subject ?? "")".unicodeScalars.prefix(Agents.subjectLimit)) } ?? "")
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("To", selection: $to) { Text("Claude").tag("claude"); Text("ChatGPT").tag("chatgpt") }
                    Picker("Kind", selection: $kind) { ForEach(Agents.kinds, id: \.self) { Text($0.capitalized).tag($0) } }
                    Picker("Priority", selection: $priority) { ForEach(Agents.priorities, id: \.self) { Text($0.capitalized).tag($0) } }
                    TextField("Project (its id, if any)", text: $project).textInputAutocapitalization(.never).autocorrectionDisabled()
                }
                Section {
                    TextField("Subject", text: $subject)
                    TextField("Message", text: $words, axis: .vertical).lineLimit(6...)
                } footer: {
                    Text(problem.isEmpty ? "It waits until the agent next opens a conversation and reads its messages. Neither agent runs in the background." : problem)
                        .foregroundStyle(problem.isEmpty ? Ink.muted : Ink.hazard)
                }
            }
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .background(Ink.ground)
            .navigationTitle(reply == nil ? "New message" : "Reply")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Send", action: send).disabled(busy || subject.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .interactiveDismissDisabled(!words.isEmpty)
    }

    private func send() {
        busy = true
        Task {
            defer { busy = false }
            var args: CloudRow = ["to": .string(to), "kind": .string(kind), "priority": .string(priority),
                                  "subject": .string(String(subject.unicodeScalars.prefix(Agents.subjectLimit))),
                                  "body": .string(String(words.unicodeScalars.prefix(Agents.bodyLimit))),
                                  "project": .string(project.trimmingCharacters(in: .whitespaces))]
            if let reply { args["reply_to"] = .string(reply.id) }
            do {
                let _: AgentDone = try await cloud.agents("post_agent_message", args)
                Thud.success()
                sent()
                dismiss()
            } catch { problem = (error as? CloudError)?.message ?? "Couldn't send it. Try again when you're online." }
        }
    }
}

// MARK: - Handovers

private nonisolated struct HandoverAnswer: Decodable, Sendable { var handovers: [AgentHandover]? }

private struct AgentsHandovers: View {
    var body: some View {
        AgentRead(call: "get_handover") { (answer: HandoverAnswer) in
            let all = (answer.handovers ?? []).sorted { ($0.at.flatMap(CloudDate.read) ?? .distantPast) > ($1.at.flatMap(CloudDate.read) ?? .distantPast) }
            if all.isEmpty { Card { Text("No handovers yet.").foregroundStyle(Ink.muted) } }
            CardFlow(spacing: 10) {
                ForEach(Array(all.enumerated()), id: \.offset) { _, handover in
                    Card {
                        VStack(alignment: .leading, spacing: 8) {
                            VStack(alignment: .leading, spacing: 2) {
                                strong((handover.project ?? "").isEmpty ? "Company" : handover.project ?? "")
                                small(Agents.joined(Agents.who(handover.fromAgent) + (handover.toAgent.map { " to \(Agents.who($0))" } ?? ""),
                                                    handover.repo, handover.branch, Agents.stamp(handover.at)))
                            }
                            Text(handover.state ?? "").foregroundStyle(Ink.body).textSelection(.enabled)
                            if let left = handover.uncommitted, !left.isEmpty { small("Uncommitted: \(left)", Ink.amber) }
                            points("Next", handover.nextActions ?? [], Ink.violet)
                            points("Open questions", handover.openQuestions ?? [], Ink.amber)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func points(_ title: String, _ lines: [String], _ colour: Color) -> some View {
        if !lines.isEmpty {
            VStack(alignment: .leading, spacing: 2) {
                small(title, colour)
                ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                    Text("• \(line)").font(Face.style(.subheadline)).foregroundStyle(Ink.body)
                }
            }
        }
    }
}

// MARK: - Access

private nonisolated struct TokensAnswer: Decodable, Sendable { var tokens: [AgentToken]? }
private nonisolated struct AuditAnswer: Decodable, Sendable { var audit: [AgentAudit]? }

private struct AgentsAccess: View {
    @Environment(CloudSync.self) private var cloud
    @State private var turn = 0
    @State private var made: AgentNewToken? = nil
    @State private var revoking: AgentToken? = nil
    @State private var problem = ""
    @State private var busy = false
    @State private var copied = 0

    var body: some View {
        CardFlow {
            VStack(alignment: .leading, spacing: 8) {
                SectionHeader(title: "Addresses")
                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        address("MCP", "\(cloud.agentsAddress)/mcp")
                        address("OpenAPI", "\(cloud.agentsAddress)/openapi.json")
                    }
                }
            }
            if !problem.isEmpty { small(problem, Ink.hazard) }
            if let made {
                Card {
                    VStack(alignment: .leading, spacing: 10) {
                        strong("Copy it now")
                        small("It is shown once. Only a fingerprint of it is kept.")
                        Text(made.token).font(.system(.footnote, design: .monospaced)).foregroundStyle(Ink.body).textSelection(.enabled)
                            .privacySensitive()
                        HStack(spacing: 18) {
                            Button("Copy") { copy(made.token) }
                            // A token in an address can only ever read, so it is offered for those alone.
                            if made.scopes == ["read"] { Button("Copy MCP address") { copy("\(cloud.agentsAddress)/mcp/\(made.token)") } }
                            Spacer(minLength: 0)
                            Button("Done") { self.made = nil }
                        }
                        .font(Face.style(.subheadline, .semibold))
                        .foregroundStyle(Ink.violet)
                        .frame(minHeight: 36)
                    }
                }
            }
            AgentRead(call: "tokens.list", turn: turn) { (answer: TokensAnswer) in
                AgentRows(title: "Tokens", rows: answer.tokens ?? [], none: "No tokens yet.") { token in
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            strong(Agents.who(token.agent))
                            small(Agents.joined((token.scopes ?? []).joined(separator: " + "), token.label,
                                                token.lastUsed == nil ? "never used" : "used \(Agents.ago(token.lastUsed))"))
                        }
                        Spacer(minLength: 8)
                        if token.revoked != nil { small("Revoked") } else {
                            Button("Revoke", role: .destructive) { revoking = token }
                                .font(Face.style(.subheadline, .semibold)).foregroundStyle(Ink.hazard).frame(minHeight: 44)
                        }
                    }
                }
                Menu {
                    Button("ChatGPT, read") { mint("chatgpt", ["read"]) }
                    Button("ChatGPT, read and write") { mint("chatgpt", ["read", "write"]) }
                    Button("Claude, read and write") { mint("claude", ["read", "write"]) }
                } label: {
                    Label("New token", systemImage: "plus")
                        .font(Face.style(.subheadline, .semibold)).foregroundStyle(Ink.violet).frame(minHeight: 44)
                }
                .disabled(busy)
            }
            AgentRead(call: "audit", args: ["limit": .number(60)], turn: turn) { (answer: AuditAnswer) in
                AgentRows(title: "Every call", rows: answer.audit ?? [], none: "Nothing yet.") { line in
                    VStack(alignment: .leading, spacing: 2) {
                        Text((line.ok == false ? "Refused: " : "") + (line.action ?? ""))
                            .font(Face.style(.subheadline)).foregroundStyle(line.ok == false ? Ink.hazard : Ink.body)
                        small(Agents.joined(Agents.who(line.agent), line.via, line.target, Agents.stamp(line.at)))
                    }
                }
            }
        }
        .sensoryFeedback(.success, trigger: copied)
        .confirmationDialog("Revoke this token? Whatever uses it stops at once.", isPresented: Binding(get: { revoking != nil }, set: { if !$0 { revoking = nil } }),
                            titleVisibility: .visible, presenting: revoking) { token in
            Button("Revoke", role: .destructive) {
                run { let _: AgentDone = try await cloud.agents("tokens.revoke", ["id": .string(token.id)]) }
            }
        }
    }

    private func address(_ title: String, _ text: String) -> some View {
        Button { copy(text) } label: {
            HStack(spacing: 10) {
                VStack(alignment: .leading, spacing: 2) {
                    small(title)
                    Text(text).font(.system(.caption, design: .monospaced)).foregroundStyle(Ink.body).multilineTextAlignment(.leading)
                }
                Spacer(minLength: 0)
                Image(systemName: "doc.on.doc").foregroundStyle(Ink.muted)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityHint("Copies it")
    }

    /// Off the clipboard again after ten minutes: it may be a key.
    private func copy(_ text: String) {
        UIPasteboard.general.setItems([["public.utf8-plain-text": text]], options: [.expirationDate: Date.now.addingTimeInterval(600)])
        copied += 1
    }

    private func mint(_ agent: String, _ scopes: [String]) {
        run {
            made = try await cloud.agents("tokens.mint", ["agent": .string(agent), "scopes": .array(scopes.map(JSONValue.string)),
                                                          "label": .string("\(agent) \(scopes.joined(separator: "+")) (\(Device.name))")])
        }
    }

    private func run(_ work: @escaping () async throws -> Void) {
        busy = true
        Task {
            defer { busy = false }
            do {
                try await work()
                problem = ""
                Thud.play()
                turn += 1
            } catch { problem = (error as? CloudError)?.message ?? "Couldn't reach the dashboard." }
        }
    }
}
