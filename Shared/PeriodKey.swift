import Foundation

enum PeriodKey {

    static func daily(for date: Date, calendar: Calendar = .current) -> String {
        let logical = DailyReset.logicalDay(for: date, calendar: calendar)
        let comps = calendar.dateComponents([.year, .month, .day], from: logical)
        return String(format: "%04d-%02d-%02d", comps.year ?? 0, comps.month ?? 0, comps.day ?? 0)
    }

    static func weekly(for date: Date, calendar: Calendar = .current) -> String {
        WeekKey.current(now: date, calendar: calendar)
    }
}
