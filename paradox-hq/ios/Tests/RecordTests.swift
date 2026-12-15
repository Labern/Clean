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

    // MARK: Time frames and the line (the server's tally, as every client shows it)

    private let counted = """
    { "projects": [
      { "id": "a", "name": "A", "status": "building", "touched": "2026-12-01",
        "live": { "frames": { "today": { "n": 1, "c": 1 }, "week": { "n": 9, "c": 4 }, "month": { "n": 20, "c": 9 },
                              "year": { "n": 80, "c": 30 }, "all": { "n": 80, "c": 30 }, "first": "2026-07-01" },
                  "milestones": [{ "date": "2026-07-01", "id": "a", "name": "A", "type": "started", "text": "Began" }] },
        "history": [{ "date": "2026-07-01", "event": "Began", "type": "started" }] },
      { "id": "b", "name": "B", "status": "building", "touched": "2026-12-10",
        "live": { "frames": { "today": { "n": 0, "c": 0 }, "week": { "n": 2, "c": 0 }, "month": { "n": 40, "c": 1 },
                              "year": { "n": 41, "c": 1 }, "all": { "n": 41, "c": 1 } } } }
    ],
    "totals": { "today": { "n": 1, "c": 1 }, "week": { "n": 11, "c": 4 }, "month": { "n": 60, "c": 10 },
                "year": { "n": 121, "c": 31 }, "all": { "n": 672, "c": 400 }, "first": "2026-06-18" },
    "chronology": [
      { "date": "2026-12-10", "id": "b", "name": "B", "type": "shipped", "text": "Shipped" },
      { "date": "2026-12-10", "id": "a", "name": "A", "type": "note", "text": "Same day" },
      { "date": "2026-07-01", "id": "a", "name": "A", "type": "started", "text": "Began", "link": "https://example.com" }
    ],
    "counted": { "complete": false, "read": 12, "repos": 63 } }
    """

    private func countedFile() throws -> RecordFile {
        try JSONDecoder().decode(RecordFile.self, from: Data(counted.utf8))
    }

    @Test func readsEveryTimeFrameTheServerCounted() throws {
        let read = try countedFile()
        #expect(read.totals?[.all].n == 672)
        #expect(read.totals?[.week].c == 4)
        #expect(read.totals?.first == "2026-06-18")
        #expect(read.counted?.complete == false)
        #expect(read.counted?.repos == 63)
        #expect(read.projects[0].live?.frames?[.month].n == 20)
        #expect(read.projects[0].live?.milestones?.first?.type == "started")
        #expect(read.projects[0].history?.first?.type == "started")
        #expect(read.chronology?.count == 3)
        #expect(read.chronology?.last?.link == "https://example.com")
    }

    @Test func aFrameMissingCountsAsNone() {
        let frames = RecordFrames(today: nil, week: .init(n: 3, c: 1), month: nil, year: nil, all: nil, first: nil)
        #expect(frames[.today].n == 0)
        #expect(frames[.week].words == "3 versions · 1 with Claude")
        #expect(RecordTally(n: 1, c: 0).words == "1 version")
        #expect(RecordTally(n: 0, c: 0).words == "")
    }

    @Test func groupsSortByVersionsInTheFrameExceptAllTime() throws {
        let all = try countedFile().projects
        #expect(Records.group(all, .building, by: .week).map(\.id) == ["a", "b"])
        #expect(Records.group(all, .building, by: .month).map(\.id) == ["b", "a"])
        #expect(Records.group(all, .building, by: .all).map(\.id) == ["b", "a"])
    }

    @Test func theLineUsesTheServersChronologyOrElseTheHistories() throws {
        #expect(Records.moments(try countedFile()).count == 3)
        let fallback = Records.moments(try file())
        #expect(fallback.map(\.text) == ["First AI app"])
        #expect(fallback.first?.type == "note")
    }

    @Test func theFrameNamesAndTheSettingMatchTheSite() {
        #expect(RecordFrame.key == "projects-frame")
        #expect(RecordFrame.allCases.map(\.rawValue) == ["today", "week", "month", "year", "all"])
        #expect(RecordFrame.all.title == "All time")
    }

    @Test func theLineKeepsOnlyTheFrameAndNeverOverlapsLabels() throws {
        let moments = try countedFile().chronology ?? []
        let now = Date(timeIntervalSince1970: ChronologyLayout.noon("2026-12-11")!)
        let week = try #require(ChronologyLayout(moments: moments, frame: .week, now: now))
        #expect(week.placed.count == 2)
        let all = try #require(ChronologyLayout(moments: moments, frame: .all, now: now))
        #expect(all.placed.count == 3)
        // Oldest first along the line, each at least a gap past the one before.
        let xs = all.placed.map(\.x)
        #expect(xs == xs.sorted())
        for (a, b) in zip(xs, xs.dropFirst()) { #expect(b - a >= ChronologyLayout.gap - 0.001) }
        // Labels in the same row never overlap; rows alternate above and below the line.
        for row in Set(all.placed.map(\.row)) {
            let same = all.placed.filter { $0.row == row }.map(\.x)
            for (a, b) in zip(same, same.dropFirst()) { #expect(b - a > ChronologyLayout.label) }
            let above = all.placed.first { $0.row == row }!.y < all.mid
            #expect(above == (row % 2 == 0))
        }
        #expect(all.now <= all.width)
        #expect(ChronologyLayout(moments: moments, frame: .today, now: now.addingTimeInterval(86_400 * 30)) == nil)
    }

    @MainActor @Test func theLineDatesReadAsTheSiteWritesThem() {
        #expect(ChronologyLine.date("2026-12-11") == "11 Dec 26")
        #expect(FrameBar.month("2026-06-18") == "Jun 2026")
    }

    @Test func thingsInsideAProjectAreTuckedIntoIt() {
        let all = [
            RecordProject(id: "home", name: "Homepages", status: "live"),
            RecordProject(id: "h10", name: "Homepage 10", status: "archived", parent: "home", tags: ["inside"]),
            RecordProject(id: "h2", name: "Homepage 2", status: "live", parent: "home", tags: ["found", "inside"]),
            RecordProject(id: "app", name: "App", status: "building", parent: "home", tags: ["ios"]),
            // Its parent isn't in the record: it has to stay where it can be seen.
            RecordProject(id: "lost", name: "Lost", status: "live", parent: "gone", tags: ["inside"]),
            RecordProject(id: "loose", name: "Loose", status: "live", tags: ["inside"]),
        ]
        #expect(Records.listed(all).map(\.id) == ["home", "app", "lost", "loose"])
        #expect(Records.within(all[0], in: all).map(\.id) == ["h2", "h10"])
        #expect(Records.children(of: all[0], in: all).map(\.id) == ["app"])
        #expect(Records.tally(Records.within(all[0], in: all)) == "1 live · 1 removed")
        // Every project is either in the list or inside one that is.
        let reached = Set(Records.listed(all).flatMap { [$0.id] + Records.within($0, in: all).map(\.id) })
        #expect(reached == Set(all.map(\.id)))
        let file = RecordFile(version: 1, updated: "2026-12-15", projects: all, chronology: [
            .init(date: "2026-12-15", id: "h2", name: "Homepage 2", type: "started", text: "Built"),
            .init(date: "2026-12-15", id: "app", name: "App", type: "started", text: "Began"),
        ])
        #expect(Records.moments(file, listedOnly: true).map(\.id) == ["app"])
        #expect(Records.moments(file).count == 2)
    }
}
