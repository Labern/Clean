import Testing
import Foundation
@testable import ParadoxHQ

/// The Work card's picked day: the same stretch as the site's `dayCard`.
struct WorkDayTests {
    private var london: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/London")!
        return c
    }
    private func at(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 0, _ min: Int = 0) -> Date {
        london.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    @Test func aDayIsMidnightToMidnightWithItsOwn24Bars() throws {
        let now = at(2026, 12, 15, 17)
        let day = try #require(WorkDay("2026-12-09", now: now, calendar: london))
        #expect(day.start == at(2026, 12, 9))
        #expect(day.end < at(2026, 12, 10) && day.end > at(2026, 12, 9, 23, 59))
        let bars = WorkLedger.buckets([(at(2026, 12, 9, 0, 5), 1), (at(2026, 12, 9, 23, 50), 2), (at(2026, 12, 10), 4)],
                                      unit: .hour, count: 24, now: day.lastHour, calendar: london)
        #expect(bars.count == 24 && bars.first?.date == day.start)
        #expect(bars.first?.amount == 1 && bars.last?.amount == 2)
    }

    @Test func todayEndsNowAndTheFutureAndNonsenseAreRefused() {
        let now = at(2026, 12, 15, 17)
        #expect(WorkDay("2026-12-15", now: now, calendar: london)?.end == now)
        for bad in ["", "2026-12-16", "2026-02-31", "yesterday", "2026-1-2"] {
            #expect(WorkDay(bad, now: now, calendar: london) == nil)
        }
    }

    @Test func pickingTodayKeepsNothing() {
        let now = at(2026, 12, 15, 17)
        #expect(WorkDay.kept(at(2026, 12, 15, 3), now: now, calendar: london) == "")
        #expect(WorkDay.kept(at(2026, 12, 14, 23), now: now, calendar: london) == "2026-12-14")
        #expect(WorkDay.recent(now: now, calendar: london).first == at(2026, 12, 14))
    }

    @Test func skipCiIsNotRead() {
        let entry = WorkEntry.read(id: "a", date: .now, repo: "r", branches: [], message: "fix(hq): the tick [skip ci]")
        #expect(!entry.line.contains("skip ci"))
    }
}
