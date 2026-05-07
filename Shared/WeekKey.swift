import Foundation

enum WeekKey {

    /// Returns the Sun-anchored week key for `now` as the date of that week's Sunday at midnight,
    /// formatted YYYY-MM-DD. The "now" is first translated through DailyReset.logicalDay so the week
    /// boundary follows the same 4 AM rollover as daily periods.
    static func current(now: Date = .now, calendar: Calendar = .current) -> String {
        let sunday = sundayOfWeek(containing: now, calendar: calendar)
        let comps = calendar.dateComponents([.year, .month, .day], from: sunday)
        return String(format: "%04d-%02d-%02d", comps.year ?? 0, comps.month ?? 0, comps.day ?? 0)
    }

    /// Sunday of the Sun→Sat week containing `date` (after applying the daily-reset rollover).
    static func sundayOfWeek(containing date: Date, calendar: Calendar = .current) -> Date {
        let logical = DailyReset.logicalDay(for: date, calendar: calendar)
        let weekdayNum = calendar.component(.weekday, from: logical)   // 1=Sun ... 7=Sat
        let daysBackToSunday = weekdayNum - 1
        return calendar.date(byAdding: .day, value: -daysBackToSunday, to: logical) ?? logical
    }
}
