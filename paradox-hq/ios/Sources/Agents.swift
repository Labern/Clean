import SwiftUI

// Agents: the one record Claude and ChatGPT both work from, as the owner sees it. Everything comes from the
// server's `hq` function (dash/site/lib/hq.js), the same one the agents use and the same one the site's Agents
// tab reads, so all of them show the same thing. Owner and admins only: the server decides that.
//
// Held in memory while the page is open, never written to this device.

/// Text that may be missing: the server leaves out, or sends null for, what it has no value for.
nonisolated struct AgentActivity: Decodable, Equatable, Sendable {
    var id: String?
    var at: String?
    var agent: String?
    var project: String?
    var kind: String?
    var title: String?
    var body: String?
    var sourceUrl: String?
    var repo: String?
}

nonisolated struct AgentFocus: Decodable, Equatable, Sendable {
    var value: String?
    var updated: String?
    var agent: String?
}

nonisolated struct AgentTask: Decodable, Equatable, Identifiable, Sendable {
    var id: String
    var project: String?
    var title: String?
    var status: String?
    var priority: Int?
    var assignee: String?
    var blocker: String?
    var nextAction: String?
}

nonisolated struct AgentMessage: Decodable, Equatable, Identifiable, Sendable {
    var id: String
    var at: String?
    var fromAgent: String?
    var toAgent: String?
    var project: String?
    var kind: String?
    var priority: String?
    var subject: String?
    var body: String?
    var status: String?
    var thread: String?
    var receivedAt: String?
    var resolution: String?
}

nonisolated struct AgentHandover: Decodable, Equatable, Sendable {
    var id: String?
    var at: String?
    var project: String?
    var fromAgent: String?
    var toAgent: String?
    var repo: String?
    var branch: String?
    var state: String?
    var nextActions: [String]?
    var openQuestions: [String]?
    var uncommitted: String?
}

nonisolated struct AgentToken: Decodable, Equatable, Identifiable, Sendable {
    var id: String
    var agent: String?
    var label: String?
    var scopes: [String]?
    var created: String?
    var lastUsed: String?
    var revoked: String?
}

/// The only time a token is ever seen: the server keeps nothing but its hash.
nonisolated struct AgentNewToken: Decodable, Equatable, Sendable {
    var token: String
    var agent: String?
    var scopes: [String]?
}

nonisolated struct AgentAudit: Decodable, Equatable, Sendable {
    var at: String?
    var agent: String?
    var via: String?
    var action: String?
    var target: String?
    var ok: Bool?
}

nonisolated struct AgentBriefing: Decodable, Equatable, Sendable {
    nonisolated struct Other: Decodable, Equatable, Identifiable, Sendable {
        var id: String
        var lastSeen: String?
        var sinceCount: Int?
    }
    nonisolated struct Sync: Decodable, Equatable, Sendable {
        var source: String?
        var at: String?
        var ok: Bool?
        var detail: JSONValue?

        var words: String {
            guard case .object(let detail)? = detail else { return "" }
            return [detail["added"]?.int.map { "\($0) new" }, detail["error"]?.string].compactMap { $0 }.joined(separator: " · ")
        }
    }
    var since: String?
    var focus: AgentFocus?
    var inbox: [AgentMessage]?
    var others: [Other]?
    var sync: [Sync]?
}

nonisolated enum Agents {
    static func who(_ agent: String?) -> String {
        switch agent ?? "" {
        case "owner": "You"
        case "claude": "Claude"
        case "chatgpt": "ChatGPT"
        case "github": "GitHub"
        case "": "Unknown"
        default: agent ?? ""
        }
    }

    static let kinds = ["question", "research", "review", "assignment", "handover", "proposal", "finding", "issue", "reply", "note"]
    static let priorities = ["urgent", "high", "normal", "low"]
    static let subjectLimit = 200, bodyLimit = 20_000

    static func status(_ status: String?) -> String {
        switch status ?? "" {
        case "queued": "Queued"
        case "received": "Received"
        case "acknowledged": "Taken on"
        case "resolved": "Resolved"
        default: (status ?? "").capitalized
        }
    }

    static func stamp(_ text: String?) -> String {
        text.flatMap(CloudDate.read)?.formatted(.dateTime.day().month(.abbreviated).hour().minute()) ?? ""
    }

    static func ago(_ text: String?) -> String {
        text.flatMap(CloudDate.read)?.formatted(.relative(presentation: .named)) ?? ""
    }

    static func joined(_ parts: String?...) -> String { parts.compactMap { $0 }.filter { !$0.isEmpty }.joined(separator: " · ") }

    /// Conversations, the one with the latest word first; each in the order it was written.
    static func threads(_ messages: [AgentMessage]) -> [[AgentMessage]] {
        func at(_ m: AgentMessage?) -> Date { m?.at.flatMap(CloudDate.read) ?? .distantPast }
        return Dictionary(grouping: messages) { $0.thread ?? $0.id }.values
            .map { $0.sorted { at($0) != at($1) ? at($0) < at($1) : $0.id < $1.id } }
            .sorted { at($0.last) != at($1.last) ? at($0.last) > at($1.last) : $0[0].id < $1[0].id }
    }

    static func read<T: Decodable>(_ type: T.Type, _ data: Data) throws -> T {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode(type, from: data)
    }
}

extension CloudSync {
    /// One call to the agents' own server function, as `db.store.read('hq', { call, args })` on the site.
    func agents<T: Decodable & Sendable>(_ call: String, _ args: CloudRow = [:], as type: T.Type = T.self) async throws -> T {
        if Launch.unlocked { return try Agents.read(type, AgentSamples.answer(call)) }
        guard available, signedIn, let api else { throw CloudError(code: 401, message: "Not signed in to the dashboard.") }
        do {
            return try Agents.read(type, try await api.call("hq", ["call": .string(call), "args": .object(args)]))
        } catch let error as CloudError where error.code == 401 {
            // The function answers everyone it doesn't serve this way, so it is no sign that the sign-in ended.
            throw CloudError(code: 401, message: "Only the owner and admins can see this.")
        }
    }

    /// Where the agents themselves reach the record.
    var agentsAddress: String { config.map { $0.url.appending(path: "functions/v1/hq").absoluteString } ?? "https://example.com/hq" }
}

/// Made-up answers for the screenshots and the tests, in the server's own shape; never shown on a real device.
nonisolated enum AgentSamples {
    static func answer(_ call: String) -> Data {
        let now = Date.now
        func at(_ hours: Double) -> String { CloudDate.write(now.addingTimeInterval(-hours * 3600)) }
        let message = { (id: String, thread: String, from: String, to: String, status: String, hours: Double, subject: String, body: String) in
            #"{"id":"\#(id)","thread":"\#(thread)","at":"\#(at(hours))","from_agent":"\#(from)","to_agent":"\#(to)","project":"example","kind":"question","priority":"high","subject":"\#(subject)","body":"\#(body)","status":"\#(status)","reply_to":null,"received_at":null,"resolution":""}"#
        }
        let mail = [message("m1", "m1", "chatgpt", "claude", "received", 5, "Example question", "Which of the two layouts did he choose?"),
                    message("m2", "m1", "claude", "chatgpt", "queued", 2, "Re: Example question", "The second one, on every screen."),
                    message("m3", "m3", "claude", "owner", "queued", 1, "Example for you", "The example build is ready to look at.")]
        let text = switch call {
        case "get_briefing":
            #"{"since":"\#(at(168))","focus":{"key":"focus","value":"Finish the example before the end of the year","updated":"\#(at(30))","agent":"owner"},"inbox":[\#(mail[2])],"others":[{"id":"chatgpt","name":"ChatGPT","last_seen":"\#(at(4))","since_count":12},{"id":"claude","name":"Claude","last_seen":"\#(at(0.2))","since_count":87},{"id":"github","name":"GitHub","last_seen":null,"since_count":214}],"sync":[{"source":"github","at":"\#(at(0.5))","ok":true,"detail":{"added":6}},{"source":"example","at":"\#(at(9))","ok":false,"detail":{"error":"No answer"}}]}"#
        case "get_current_priorities":
            #"{"tasks":[{"id":"t1","project":"example","title":"Example first task","status":"doing","priority":0,"assignee":"claude","blocker":"","next_action":"Look at it on the phone"},{"id":"t2","project":"","title":"Example second task, with a title long enough to run on","status":"blocked","priority":1,"assignee":null,"blocker":"a signature","next_action":""}]}"#
        case "get_recent_activity":
            #"{"count":3,"by_project":{"example":2,"other":1},"activity":[{"id":"1","at":"\#(at(1))","agent":"github","project":"example","kind":"commit","title":"Added: the example page","body":"","source_url":"https://example.com/1","repo":"Example/hq"},{"id":"2","at":"\#(at(3))","agent":"claude","project":"example","kind":"work","title":"Checked every screen","body":"At two sizes, light and dark.","source_url":"","repo":""},{"id":"3","at":"\#(at(20))","agent":"chatgpt","project":"other","kind":"research","title":"Read about the other thing","body":"","source_url":"","repo":""}]}"#
        case "get_agent_messages": #"{"messages":[\#(mail.joined(separator: ","))]}"#
        case "get_handover":
            #"{"handovers":[{"id":"h1","at":"\#(at(6))","project":"example","from_agent":"claude","to_agent":"chatgpt","repo":"Example/hq","branch":"main","state":"The page is built and tested. The words still need a second look.","next_actions":["Read the words aloud","Ship it"],"open_questions":["Is the title final?"],"uncommitted":"notes.md"}]}"#
        case "tokens.list":
            #"{"tokens":[{"id":"k1","agent":"chatgpt","label":"Example label","scopes":["read"],"created":"\#(at(200))","last_used":"\#(at(4))","revoked":null},{"id":"k2","agent":"claude","label":"","scopes":["read","write"],"created":"\#(at(300))","last_used":null,"revoked":"\#(at(100))"}]}"#
        case "tokens.mint": #"{"id":"k3","agent":"chatgpt","scopes":["read"],"token":"example-token-not-a-real-one"}"#
        case "audit":
            #"{"audit":[{"id":2,"at":"\#(at(0.1))","agent":"owner","token":null,"via":"dashboard","action":"get_briefing","target":"","ok":true,"detail":{},"ip":""},{"id":1,"at":"\#(at(2))","agent":null,"token":null,"via":"rest","action":"GET /v1/tokens","target":"","ok":false,"detail":{},"ip":""}]}"#
        default: "{}"
        }
        return Data(text.utf8)
    }
}
