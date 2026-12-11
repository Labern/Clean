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

    /// The `ledger` function's answer (and `readings.data`): the file plus when and how it was read, and
    /// the live activity the server works out from GitHub and Claude.
    @Test func readsTheServersAnswerWithLiveActivity() throws {
        let answer = """
        { "version": 1, "updated": "2026-12-11", "fetched": "2026-12-11T22:00:00Z", "problem": "", "sha": "abc",
          "projects": [
            { "id": "hq", "name": "HQ", "status": "building", "touched": "2026-11-01",
              "live": { "lastPush": "2026-12-10", "pushes7": 4, "pushes30": 12, "claude7": 80, "sessions": [{ "id": "x" }],
                        "recent": [{ "date": "2026-12-10", "line": "Added: iPad", "session": "session_01ABC" },
                                   { "date": "2026-12-09", "line": "Fixed: x", "session": "https://claude.ai/code/session_02" }],
                        "active": true } },
            { "id": "found", "name": "Found", "status": "building", "auto": true }
          ] }
        """
        let read = try JSONDecoder().decode(RecordFile.self, from: Data(answer.utf8))
        #expect(read.problem == "")
        let hq = read.projects[0]
        #expect(hq.live?.pushes7 == 4)
        #expect(hq.live?.recent?.first?.claude?.absoluteString == "https://claude.ai/code/session_01ABC")
        #expect(hq.live?.recent?.last?.claude?.absoluteString == "https://claude.ai/code/session_02")
        // A push after the record's own date counts: it is not gone quiet.
        #expect(hq.lastDay == "2026-12-10")
        #expect(Records.quiet(read.projects, now: now).isEmpty)
        #expect(read.projects[1].auto == true)
    }
}
