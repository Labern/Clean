import Testing
import Foundation
@testable import ParadoxHQ

/// The Agents page's reading of the server, and the Summary.
struct AgentsTests {
    @Test func readsEveryAnswerInTheServersOwnShape() throws {
        let brief = try Agents.read(AgentBriefing.self, AgentSamples.answer("get_briefing"))
        #expect(brief.focus?.agent == "owner" && brief.others?.count == 3 && brief.inbox?.first?.toAgent == "owner")
        #expect(brief.others?.last?.lastSeen == nil && brief.others?.last?.sinceCount == 214)
        #expect(brief.sync?.map(\.words) == ["6 new", "No answer"])
        // Never set, nobody yet, and fields this build has never heard of.
        let bare = try Agents.read(AgentBriefing.self, Data(#"{"focus":null,"inbox":[],"others":[],"sync":[{"source":"x","ok":true,"detail":{},"extra":{"a":[1]}}],"new":7}"#.utf8))
        #expect(bare.focus == nil && bare.sync?.first?.words == "")
    }

    @Test func conversationsAreInOrderWithTheLatestFirst() throws {
        func message(_ id: String, _ thread: String, _ at: String) throws -> AgentMessage {
            try Agents.read(AgentMessage.self, Data(#"{"id":"\#(id)","thread":"\#(thread)","at":"\#(at)"}"#.utf8))
        }
        let threads = Agents.threads([try message("b", "a", "2026-12-12T10:00:00Z"), try message("c", "c", "2026-12-11T10:00:00Z"), try message("a", "a", "2026-12-10T10:00:00Z")])
        #expect(threads.map { $0.map(\.id) } == [["a", "b"], ["c"]])
        #expect(Agents.threads([]).isEmpty)
    }

    @Test func everyProjectIsInOneGroupOfTheSummary() throws {
        let now = try #require(Records.day("2026-12-15"))
        func p(_ id: String, _ status: String, _ touched: String?, kind: String = "app", tags: [String] = [], parent: String? = nil) -> RecordProject {
            RecordProject(id: id, name: id, kind: kind, status: status, stage: "stage \(id)", next: "next \(id)", parent: parent, touched: touched, tags: tags)
        }
        let all = [p("top", "building", "2026-12-01", tags: ["top"]), p("fresh", "building", "2026-12-14"), p("held", "building", "2026-12-14", tags: ["waiting"]),
                   p("old", "building", "2026-10-03"), p("older", "paused", "2026-10-01"), p("edge", "building", "2026-12-01"), p("undated", "paused", nil),
                   p("left", "live", "2026-08-01"), p("idea", "idea", "2026-12-14"), p("car", "building", "2026-12-14", kind: "life"),
                   p("gone", "archived", "2026-12-14"), p("page", "live", "2026-12-14", tags: ["inside"], parent: "fresh")]
        let s = RecordSummary(all, now: now)
        #expect(s.top.map(\.id) == ["top"] && s.active.map(\.id) == ["fresh"] && s.waiting.map(\.id) == ["held"] && s.resting.map(\.id) == ["left"])
        #expect(s.ideas.map(\.id) == ["idea"] && s.life.map(\.id) == ["car"])
        // Fourteen days is already buried, and a project with no date comes last.
        #expect(s.buried.map(\.month) == ["2026-12", "2026-10", ""] && s.buried.map { $0.projects.map(\.id) } == [["edge"], ["old", "older"], ["undated"]])
        #expect(s.text.contains("What matters most\n- top: next top") && s.text.contains("Not dated: undated") && !s.text.contains("gone") && !s.text.contains("page"))
        #expect(RecordSummary([]).text.isEmpty)
        // Life is never among the things made.
        #expect(!Records.listed(all).contains { $0.id == "car" })
    }

    @Test func theVersionOutOnEachPlatformIsRead() throws {
        let json = #"{"projects":[{"id":"a","name":"A","versions":[{"platform":"iPhone","version":"1.2","date":"2026-12-11","note":"x"},{"platform":"Web","version":"live","date":"","note":""}]},{"id":"b","name":"B","versions":[]},{"id":"c","name":"C"}]}"#
        let file = try JSONDecoder().decode(RecordFile.self, from: Data(json.utf8))
        #expect(file.projects.map { $0.versions?.count } == [2, 0, nil] && file.projects[0].versions?[0].version == "1.2")
    }

    @Test func aNewPasswordIsLongTypedTwiceAndNew() {
        #expect(PasswordSheet.ready("old", "ten-letters", "ten-letters"))
        #expect(!PasswordSheet.ready("", "ten-letters", "ten-letters") && !PasswordSheet.ready("old", "short", "short"))
        #expect(!PasswordSheet.ready("old", "ten-letters", "ten-letterz") && !PasswordSheet.ready("ten-letters", "ten-letters", "ten-letters"))
    }

    /// Closing the app offline loses no change, and what is on the disk can't be read without the key.
    @MainActor @Test func aChangeNotYetSentOutlivesTheApp() throws {
        let folder = URL.temporaryDirectory.appending(path: "waiting-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: folder) }
        let file = folder.appending(path: "applications.waiting")
        let box = Strongbox(folder: folder) { _ in Data(repeating: 3, count: 32) }
        let cloud = CloudSync(config: nil)
        let first = ApplicationStore(file: file, box: box)
        first.move("a", to: .offer, cloud: cloud)
        let raw = try Data(contentsOf: file)
        #expect(raw.range(of: Data("offer".utf8)) == nil && raw.range(of: Data("status".utf8)) == nil)

        let second = ApplicationStore(file: file, box: box)
        second.move("b", to: .hired, cloud: cloud)
        #expect(second.waitingToSend == ["a": ["status": .string("offer")], "b": ["status": .string("hired")]])
        // Another device's key opens nothing, and doesn't crash.
        #expect(ApplicationStore(file: file, box: Strongbox(folder: folder) { _ in Data(repeating: 4, count: 32) }).waitingToSend.isEmpty)

        ApplicationStore(file: file, box: box).clear()
        #expect(!FileManager.default.fileExists(atPath: file.path(percentEncoded: false)))
        #expect(ApplicationStore(file: file, box: box).waitingToSend.isEmpty)
    }
}

extension SignOutTests {
    @Test func thePasswordIsCheckedBeforeItIsChanged() async throws {
        #expect(await cloud.signIn(email: "a@example.com", password: "x", new: false))
        server.wrote = []
        // The wrong one: nothing is changed, and the sign-in stands.
        server.refuses = true
        #expect(await cloud.changePassword(from: "wrong", to: "ten-letters") == "That isn't your current password.")
        #expect(server.wrote.isEmpty && cloud.signedIn && Keychain.get(CloudAccount.passwordKey) == "x")
        server.refuses = false
        #expect(await cloud.changePassword(from: "x", to: "ten-letters") == nil)
        #expect(server.wrote.first?.hasPrefix("PUT /auth/v1/user") == true && server.wrote.count == 2)
        #expect(Keychain.get(CloudAccount.passwordKey) == "ten-letters")
        await cloud.signOut(patience: 0)
        #expect(Keychain.get(CloudAccount.passwordKey) == nil)
        // Signed out, neither it nor the agents can be reached.
        server.wrote = []
        #expect(await cloud.changePassword(from: "x", to: "ten-letters") != nil)
        await #expect(throws: CloudError.self) { let _: AgentBriefing = try await cloud.agents("get_briefing") }
        #expect(server.wrote.isEmpty)
    }

    @Test func theAgentsAreAskedTheSitesWay() async throws {
        #expect(await cloud.signIn(email: "a@example.com", password: "x", new: false))
        server.wrote = []
        let _: AgentBriefing = try await cloud.agents("get_agent_messages", ["to": .string("all")])
        let sent = try #require(server.wrote.first { $0.hasPrefix("hq ") }).dropFirst(3)
        let body = try JSONDecoder().decode(CloudRow.self, from: Data(sent.utf8))
        #expect(body == ["call": .string("get_agent_messages"), "args": .object(["to": .string("all")])])
        // Someone who may not see them is told so, and isn't signed out for it.
        server.refuses = true
        await #expect(throws: CloudError.self) { let _: AgentBriefing = try await cloud.agents("get_briefing") }
        #expect(cloud.signedIn)
        server.refuses = false
        await cloud.signOut(patience: 0)
    }
}
