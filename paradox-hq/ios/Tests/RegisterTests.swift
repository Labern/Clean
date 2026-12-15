import Testing
import Foundation
@testable import ParadoxHQ

/// PARADOX OS on the phone: the register's rows and reading, with and without the server having them.
struct RegisterTests {
    private func row(_ json: String) throws -> CloudRow { try JSONDecoder().decode(CloudRow.self, from: Data(json.utf8)) }
    private func project(_ json: String) throws -> RecordProject { try JSONDecoder().decode(RecordProject.self, from: Data(json.utf8)) }

    @Test func aStoreWithoutTheColumnsGivesNoFactsAndNoIdeas() throws {
        let old = try row(#"{ "id": "a", "name": "Focus", "stage": "0.1" }"#)
        #expect(ProjectFacts(row: old) == nil)
        let next = RegisterStore.merged(.init(), with: RegisterAnswer(projects: [old], ideas: nil, reading: nil))
        #expect(next.facts.isEmpty && !next.open && next.reading == nil)
    }

    @Test func readsARow() throws {
        let facts = try #require(ProjectFacts(row: row(#"{ "id": "a", "slug": "focus", "name": "Focus", "site": "https://www.paradoxica.co.uk/focus/", "repo": "Labern/Clean:focus", "public": true, "platforms": ["mac","web"], "version": "1.2", "version_at": "2026-12-11T10:00:00Z", "version_url": null }"#)))
        #expect(facts.isPublic && facts.platforms == ["mac", "web"] && facts.version == "1.2" && facts.versionAt != nil)
        #expect(facts.siteTitle == "paradoxica.co.uk/focus")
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

    @Test func whatClaudeWaitsForIsEachOnceNewestFirst() throws {
        let reading = try JSONDecoder().decode(RegisterReading.self, from: Data("""
        { "fetched": "x", "from": "github", "projects": {
            "focus": { "version": null, "claude": [ { "id": "1", "title": "A", "state": "needs you", "updated": "2026-12-11T10:00:00Z" }, { "id": "2", "state": "done" } ] },
            "hq": { "version": { "value": null, "problem": "GitHub said 404" }, "claude": [ { "id": "1", "state": "needs you", "updated": "2026-12-11T10:00:00Z" } ] } },
          "claude": { "updated": "2026-12-11T18:58:57.716Z", "other": [ { "id": "3", "state": "needs you", "updated": "2026-12-11T12:00:00Z" } ] } }
        """.utf8))
        #expect(reading.waiting.map(\.id) == ["3", "1"])
        #expect(reading.projects?["hq"]?.version?.problem == "GitHub said 404")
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
        let next = RegisterStore.merged(old, with: RegisterAnswer(projects: [], ideas: [try row(#"{ "id": "i1", "title": "theirs" }"#), try row(#"{ "id": "i3", "title": "new" }"#)], reading: nil))
        #expect(Set(next.ideas.map(\.title)) == ["mine", "new"] && next.open)
    }

    @Test func ideasInTheRecordReadAsTheRegisterReadsThem() throws {
        let idea = try #require(Idea(record: project(#"{ "id": "x", "name": "X", "kind": "idea", "status": "building", "parent": "hq" }"#)))
        #expect(idea.status == .doing && idea.projects == ["hq"])
        #expect(Idea(record: try project(#"{ "id": "y", "name": "Y", "kind": "app", "status": "idea" }"#)) == nil)
        #expect(RegisterStore.slug("INT./EXT.") == "int-ext" && RegisterStore.slug("Découpe Café") == "decoupe-cafe")
    }
}
