import Testing
import Foundation
@testable import ParadoxHQ

/// The command centre's reading of the company's project record (dash/ledger/projects.json).
struct RecordTests {
    private let json = """
    { "version": 1, "updated": "2026-12-11T18:00:00Z", "projects": [
      { "id": "usage", "name": "Usage", "kind": "app", "status": "live", "touched": "2026-12-10",
        "payment": { "model": "free", "state": "none" }, "history": [{ "date": "2026-06-18", "event": "First AI app" }] },
      { "id": "pax", "name": "Pax Binaria", "status": "building", "parent": "usage", "touched": "2026-12-10", "extra": true },
      { "id": "old-idea", "name": "Old idea", "status": "idea", "touched": "2026-11-01" },
      { "id": "shelved", "name": "Shelved", "status": "paused", "touched": "2026-08-01" },
      { "id": "bare", "name": "Bare" }
    ] }
    """

    private func file() throws -> RecordFile {
        try JSONDecoder().decode(RecordFile.self, from: Data(json.utf8))
    }

    private var now: Date { Records.day("2026-12-11")! }

    @Test func readsTheRecordAndIgnoresUnknownFields() throws {
        let read = try file()
        #expect(read.projects.count == 5)
        #expect(read.projects[0].payment?.model == "free")
        #expect(read.projects[0].history?.first?.event == "First AI app")
    }

    @Test func groupsByStatusWithMissingStatusAsPaused() throws {
        let all = try file().projects
        #expect(Records.group(all, .live).map(\.id) == ["usage"])
        #expect(Records.group(all, .paused).map(\.id).sorted() == ["bare", "shelved"])
    }

    @Test func goneQuietIsOnlyBuildingOrIdeasUntouchedForTwoWeeks() throws {
        let all = try file().projects
        #expect(Records.quiet(all, now: now).map(\.id) == ["old-idea"])
    }

    @Test func lineageBothWays() throws {
        let all = try file().projects
        let usage = all[0]
        #expect(Records.children(of: usage, in: all).map(\.id) == ["pax"])
    }

    @Test func searchNeedsEveryWord() throws {
        let all = try file().projects
        #expect(all.filter { Records.matches($0, "pax bin") }.map(\.id) == ["pax"])
        #expect(all.filter { Records.matches($0, "") }.count == 5)
    }

    @Test func idleDays() throws {
        #expect(try file().projects[2].idle(now: now) == 40)
        #expect(try file().projects[4].idle(now: now) == nil)
    }
}
