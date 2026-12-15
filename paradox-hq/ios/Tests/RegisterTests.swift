import Testing
import Foundation
@testable import ParadoxHQ

/// PARADOX OS on the phone: the register's rows and reading, with and without the server having them.
struct RegisterTests {
    private func row(_ json: String) throws -> CloudRow { try JSONDecoder().decode(CloudRow.self, from: Data(json.utf8)) }
    private func project(_ json: String) throws -> RecordProject { try JSONDecoder().decode(RecordProject.self, from: Data(json.utf8)) }

    @Test func aStoreThatShowsNoIdeasGivesNone() {
        let next = RegisterStore.merged(.init(), with: RegisterAnswer(ideas: nil, reading: nil))
        #expect(next.facts.isEmpty && !next.open && next.reading == nil)
    }

    @Test func theServersOwnFieldsSayWhereAProjectIs() throws {
        let facts = ProjectFacts(record: try project(#"{ "id": "focus", "name": "Focus", "status": "live", "public": true, "site": "https://www.paradoxica.co.uk/focus/", "repo": "Labern/Clean:focus" }"#))
        #expect(facts.isPublic && facts.siteTitle == "paradoxica.co.uk/focus" && facts.id == "focus")
        #expect(facts.repoTitle == "Labern/Clean · focus" && facts.repoLink?.absoluteString == "https://github.com/Labern/Clean")
    }

    @Test func withoutARowTheRecordSaysByTheRegistersRules() throws {
        let live = ProjectFacts(record: try project(#"{ "id": "u", "name": "Usage", "status": "live", "repos": ["Labern/usage"], "links": [{"label":"Repo","url":"https://github.com/Labern/usage"},{"label":"Other","url":"https://o.example"},{"label":"Site","url":"https://s.example"}] }"#))
        #expect(live.site == "https://s.example" && live.repo == "Labern/usage" && live.isPublic)
        let said = ProjectFacts(record: try project(#"{ "id": "u", "name": "U", "status": "live", "public": false, "site": "", "repo": "A/B:c", "platforms": ["ios"], "version": { "from": "fixed" } }"#))
        #expect(!said.isPublic && said.site.isEmpty && said.repo == "A/B:c" && said.platforms == ["ios"])
    }

    @Test func onlyWebAddressesOpen() {
        #expect(SafeLink.web("javascript:alert(1)") == nil)
        #expect(SafeLink.web("tel:123") == nil && SafeLink.web("") == nil)
        #expect(SafeLink.web("https://a.example/x") != nil)
        #expect(ClaudeThread(id: "a", url: "https://evil.example/code/a").link == nil)
        #expect(ClaudeThread(id: "a", url: "https://claude.ai/code/a").link != nil)
    }

    @Test func whatClaudeWaitsForIsAskingFirstThenToReviewThenFailed() throws {
        let data = try JSONDecoder().decode(JSONValue.self, from: Data("""
        { "reported": "2026-12-15T18:00:00.000Z", "needs": 3, "sessions": [
            { "id": "1", "title": "A", "state": "failed", "project": "hq", "updated": "2026-12-15T12:00:00Z", "detail": "Broke", "url": "" },
            { "id": "2", "state": "working", "project": "hq" },
            { "id": "3", "state": "needs_you", "project": "", "updated": "2026-12-15T10:00:00Z", "detail": "Say push" },
            { "id": "4", "state": "review", "project": "focus", "updated": "2026-12-15T11:00:00Z" },
            { "title": "no id" } ] }
        """.utf8))
        let reading = try #require(RegisterReading(claude: data))
        #expect(reading.waiting.map(\.id) == ["3", "4", "1"])
        #expect(reading.projects?["hq"]?.claude?.map(\.id) == ["1", "2"] && reading.claude?.other?.first?.needs == "Say push")
        #expect(reading.waiting.first?.stateTitle == "Needs you")
        #expect(RegisterReading(claude: nil) == nil && RegisterReading(claude: .string("x")) == nil)
    }

    @Test func workReadOnTheServerIsTheSameWork() throws {
        let data = try JSONDecoder().decode(JSONValue.self, from: Data("""
        { "fetched": "2026-12-15T18:00:00.000Z", "problem": "", "entries": [
            { "id": "abc", "date": "2026-12-15T17:00:00.000Z", "repo": "A/B", "branches": ["main"], "raw": "feat(hq): one thing [skip ci]", "published": false, "shipped": true },
            { "id": "bad" } ],
          "claude": { "counted": "2026-12-15T17:30:00.000Z", "sessions": [ { "id": "s", "started": "2026-12-15T10:00:00.000Z", "last": "2026-12-15T11:00:00.000Z", "hours": { "2026-12-15T10": 4 }, "link": null } ] } }
        """.utf8))
        let work = try #require(ServerWork(data))
        #expect(work.entries.count == 1 && work.entries[0].project == "hq" && work.entries[0].shipped == true)
        #expect(work.sessions.first?.messages == 4 && work.counted != nil)
        // Refused before it ever read anything: no answer, so the device asks GitHub itself.
        #expect(ServerWork(.object(["entries": .array([])])) == nil && ServerWork(nil) == nil)
    }

    @Test @MainActor func anInstalledAppNeverInventsMoney() async {
        let money = MoneyStore(demo: false)
        #expect(!money.hasFigures && money.payments.isEmpty && money.disputes.isEmpty && money.payouts.isEmpty && money.available == 0)
        #expect(Bridge.needs(money: money, site: SiteMonitor(), deadlines: []).allSatisfy { !$0.title.contains("Dispute") })
    }

    @Test func moneyFromTheServerIsNeverTheExampleFigures() throws {
        func money(_ live: Bool) throws -> Snapshot? {
            Snapshot(server: try JSONDecoder().decode(JSONValue.self, from: Data("""
            { "live": \(live), "currency": "gbp", "available": 100, "pending": 5, "mrr": null, "subscribers": 2, "payouts": [], "disputes": [],
              "payments": [ { "id": "p", "amount": 999, "refunded": 0, "fee": null, "net": null, "date": "2026-12-15T17:00:00.000Z", "status": "succeeded", "who": "A" } ] }
            """.utf8)))
        }
        #expect(try money(false) == nil)
        let real = try #require(try money(true))
        #expect(real.payments.first?.amount == 999 && real.available == 100 && real.subscribers == 2 && real.mrr == nil)
    }

    @Test func anIdeaGoesUpAndComesBackTheSame() throws {
        var idea = Idea(projects: ["p1", "p2"])
        idea.title = "Say \"hi\""; idea.body = "b"; idea.status = .doing
        let back = try #require(Idea(row: JSONDecoder().decode(CloudRow.self, from: JSONEncoder().encode(idea.row))))
        #expect(back.title == idea.title && back.projects == idea.projects && back.status == .doing && back.id == idea.id)
        #expect(abs(back.created.timeIntervalSince(idea.created)) < 0.01)
    }

    @Test func anUnsentIdeaKeepsThePhonesWords() throws {
        var mine = Idea(); mine.id = "i1"; mine.title = "mine"
        var gone = Idea(); gone.id = "i2"; gone.title = "deleted elsewhere"
        var old = RegisterStore.Kept(); old.ideas = [mine, gone]; old.unsent = ["i1"]
        let next = RegisterStore.merged(old, with: RegisterAnswer(ideas: [try row(#"{ "id": "i1", "title": "theirs" }"#), try row(#"{ "id": "i3", "title": "new" }"#)], reading: nil))
        #expect(Set(next.ideas.map(\.title)) == ["mine", "new"] && next.open)
    }

    @Test func ideasInTheRecordReadAsTheRegisterReadsThem() throws {
        let idea = try #require(Idea(record: project(#"{ "id": "x", "name": "X", "kind": "idea", "status": "building", "parent": "hq" }"#)))
        #expect(idea.status == .doing && idea.projects == ["hq"])
        #expect(Idea(record: try project(#"{ "id": "y", "name": "Y", "kind": "app", "status": "idea" }"#)) == nil)
        #expect(RegisterStore.slug("INT./EXT.") == "int-ext" && RegisterStore.slug("Découpe Café") == "decoupe-cafe")
    }
}
