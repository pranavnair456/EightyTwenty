import Foundation

enum Cadence: Codable, Hashable {
    case daily
    case specificDays(Set<Weekday>)
    case weekly

    var displayName: String {
        switch self {
        case .daily:            "Daily"
        case .specificDays:     "Specific days"
        case .weekly:           "Weekly"
        }
    }

    var isWeekly: Bool {
        if case .weekly = self { return true }
        return false
    }

    func showsToday(calendar: Calendar = .current, now: Date = .now) -> Bool {
        switch self {
        case .daily:
            return true
        case .specificDays(let days):
            let logical = DailyReset.logicalDay(for: now, calendar: calendar)
            return days.contains(Weekday.from(date: logical, calendar: calendar))
        case .weekly:
            return true
        }
    }
}
