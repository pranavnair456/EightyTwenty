import Foundation

/// Anchors the daily Quote rotation to 5 AM Eastern Time, regardless of the user's local time.
/// Distinct from `DailyReset` — that's 4 AM *local* and governs the completion-period rollover.
/// The user wants the daily quote to advance at 5 AM EST/EDT *no matter what*, so this helper pins
/// the calendar to America/New_York. DST is handled automatically by the timezone.
enum QuoteDay {

    static let hour = 5

    static let timeZone: TimeZone = TimeZone(identifier: "America/New_York") ?? .current

    private static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = timeZone
        return c
    }

    /// Returns the day index (days since epoch in the EST-5AM frame) for the given instant. Same value
    /// for every moment between two consecutive 5 AM Eastern boundaries. Suitable as an index into a
    /// quote pool: `pool[index % pool.count]` cycles through quotes one per day, advancing at 5 AM EST.
    static func dayIndex(for date: Date) -> Int {
        let cal = calendar
        let shifted = cal.date(byAdding: .hour, value: -hour, to: date) ?? date
        let logicalStart = cal.startOfDay(for: shifted)
        let epoch = cal.startOfDay(for: Date(timeIntervalSince1970: 0))
        let comps = cal.dateComponents([.day], from: epoch, to: logicalStart)
        return max(comps.day ?? 0, 0)
    }

    /// The next instant at which the quote rolls over (5 AM Eastern after `date`). Used by the widget
    /// timeline to schedule a reload at the rollover boundary.
    static func nextReset(after date: Date) -> Date {
        let cal = calendar
        return cal.nextDate(after: date,
                            matching: DateComponents(hour: hour, minute: 0, second: 0),
                            matchingPolicy: .nextTime) ?? date.addingTimeInterval(60 * 60 * 24)
    }
}
