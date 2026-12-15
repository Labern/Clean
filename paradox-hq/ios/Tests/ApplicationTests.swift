import Testing
import Foundation
@testable import ParadoxHQ

/// Applications and the Work card's shared choice.
struct ApplicationTests {
    private func application(_ json: String) throws -> Application {
        try #require(Application(row: JSONDecoder().decode(CloudRow.self, from: Data(json.utf8))))
    }

    @Test func readsARowAsTheServerSendsIt() throws {
        let one = try application(#"{ "id": "a", "owner": "o", "ref": "secret", "name": " Ada ", "email": "ada@example.com", "answers": [{ "k": "what", "q": "What?", "a": "<b>x</b> [y](https://z.example)" }, { "k": "bare", "q": "", "a": "1" }, 7], "source": "s", "status": "shortlist", "notes": "n", "received": "2026-12-15T18:00:00.123456+00:00", "updated": "2026-12-15T19:00:00+00:00" }"#)
        #expect(one.name == "Ada" && one.state == .shortlist && one.answers.count == 2)
        #expect(one.answers[0].answer == "<b>x</b> [y](https://z.example)" && one.answers[1].question == "bare")
        #expect(one.updated.timeIntervalSince(one.received) > 3599)
        let bare = try application(#"{ "id": "b", "status": "something-new", "answers": null }"#)
        #expect(bare.title == "No name given" && bare.state == nil && bare.statusTitle == "Something-New" && bare.answers.isEmpty)
    }

    /// The address is typed by a stranger.
    @Test func aReplyOnlyEverGoesToOnePlainAddress() throws {
        func mail(_ email: String) throws -> String? {
            let row: CloudRow = ["id": .string("a"), "email": .string(email)]
            return try #require(Application(row: row)).mail?.absoluteString
        }
        #expect(try mail("a.b-c@example.co.uk") == "mailto:a.b-c@example.co.uk")
        for bad in ["", "nobody", "a@b", "a@b.com c@d.com", "a@b.com\nBcc: c@d.com", "a@b@c.com", "<a@b.com>"] { #expect(try mail(bad) == nil) }
        let tricky = try mail("a@b.com?bcc=x.yz") ?? ""
        #expect(!tricky.contains("?") && !tricky.contains("&") && !tricky.contains("="))
        let comma = try mail("a,b@c.com") ?? ""
        #expect(!comma.contains(","))
    }

    @Test func newFirstThenTheLatest() throws {
        let all = try [#"{ "id": "1", "status": "hired", "received": "2026-12-15T10:00:00Z" }"#, #"{ "id": "2", "status": "new", "received": "2026-12-11T10:00:00Z" }"#,
                       #"{ "id": "3", "status": "new", "received": "2026-12-12T10:00:00Z" }"#].map(application)
        #expect(Application.sorted(all).map(\.id) == ["3", "2", "1"])
    }

    @Test func whatIsStillToBeSentIsLaidOverTheServersRows() throws {
        let rows = [try application(#"{ "id": "1", "status": "new", "notes": "old" }"#)]
        let next = ApplicationStore.merged(rows, ["1": ["status": .string("offer")], "gone": ["notes": .string("x")]])
        #expect(next.count == 1 && next[0].state == .offer && next[0].notes == "old")
    }

    @MainActor @Test func signedOutThereIsNothing() async {
        let cloud = CloudSync(config: nil)
        let store = ApplicationStore()
        await store.refresh(cloud: cloud)
        #expect(!store.owner && store.all.isEmpty && store.problem.isEmpty)
        // Signing out with an application open must not leave its notes behind.
        store.note("a", "typed", cloud: cloud)
        #expect(store.unsent.isEmpty)
        #expect(await cloud.settings(WorkChoice.keys) == nil)
        #expect(await cloud.save(settings: ["work-on": .string("")]) == false)
    }

    /// The site reads `work-rolling` as true or false: the word "false" would be true there.
    @Test func theWorkChoiceIsKeptTheSitesWay() throws {
        let name = "work-choice-test"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        #expect(WorkChoice.here(defaults) == ["work-span": .string("day"), "work-rolling": .bool(false), "work-on": .string("")])
        WorkChoice.take(["work-span": .string("week"), "work-rolling": .bool(true), "work-on": .string("2026-12-09")], into: defaults)
        #expect(WorkChoice.here(defaults) == ["work-span": .string("week"), "work-rolling": .bool(true), "work-on": .string("2026-12-09")])
        WorkChoice.take(["work-span": .string("nonsense"), "work-rolling": .string("x"), "work-on": .string("<script>")], into: defaults)
        #expect(WorkChoice.here(defaults)["work-span"] == .string("week") && WorkChoice.here(defaults)["work-on"] == .string("2026-12-09"))
    }
}
