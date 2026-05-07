import Testing
import Foundation
@testable import EightyTwenty

struct WeekKeyTests {

    private let cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/New_York")!
        return c
    }()

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
    }

    // Sun → Sat week containing 2026-04-22 (Wed) is Sun 2026-04-19 → Sat 2026-04-25.
    @Test func midweekResolvesToPriorSunday() {
        #expect(WeekKey.current(now: date(2026, 4, 22), calendar: cal) == "2026-04-19")
    }

    @Test func sundayResolvesToItself() {
        #expect(WeekKey.current(now: date(2026, 4, 19), calendar: cal) == "2026-04-19")
    }

    @Test func saturdayResolvesToPriorSunday() {
        #expect(WeekKey.current(now: date(2026, 4, 25, 23), calendar: cal) == "2026-04-19")
    }

    // 2026-01-01 is a Thursday — week begins Sun 2025-12-28.
    @Test func yearBoundaryWeek() {
        #expect(WeekKey.current(now: date(2026, 1, 1), calendar: cal) == "2025-12-28")
    }

    // DST forward in US: 2026-03-08. Week begins on the Sunday itself (the day DST starts).
    @Test func dstForwardSundayResolvesToItself() {
        #expect(WeekKey.current(now: date(2026, 3, 8, 14), calendar: cal) == "2026-03-08")
    }

    // DST forward week: Wednesday 2026-03-11 should resolve to Sun 2026-03-08, not 2026-03-15.
    @Test func dstForwardMidweekResolvesCorrectly() {
        #expect(WeekKey.current(now: date(2026, 3, 11), calendar: cal) == "2026-03-08")
    }
}
