import Testing
import Foundation
@testable import EightyTwenty

struct PeriodKeyTests {

    private let cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/New_York")!
        return c
    }()

    private func date(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: h))!
    }

    @Test func dailyKeyFormatsAsISO() {
        #expect(PeriodKey.daily(for: date(2026, 4, 22), calendar: cal) == "2026-04-22")
    }

    /// Midnight on Apr 22 is still part of Apr 21's logical day under the 4 AM rollover.
    @Test func dailyKeyAtMidnightLocal() {
        #expect(PeriodKey.daily(for: date(2026, 4, 22, 0), calendar: cal) == "2026-04-21")
    }

    /// Pin down the boundary: 03:59 belongs to the previous day, 04:00 starts the new day.
    @Test func rolloverAt4AMSwitchesDay() {
        #expect(PeriodKey.daily(for: date(2026, 4, 22, 3), calendar: cal) == "2026-04-21")
        #expect(PeriodKey.daily(for: date(2026, 4, 22, 4), calendar: cal) == "2026-04-22")
    }

    @Test func weeklyMatchesWeekKeyCurrent() {
        let d = date(2026, 4, 22)
        #expect(PeriodKey.weekly(for: d, calendar: cal) == WeekKey.current(now: d, calendar: cal))
    }
}
