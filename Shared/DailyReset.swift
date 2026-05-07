import Foundation

/// Daily and weekly periods reset at this hour each day (local time), not at midnight.
/// All date-keyed logic in the app routes through here so changing the rollover hour is a one-line edit.
enum DailyReset {

    static let hour = 4

    /// Returns the start of the "logical day" the given instant belongs to.
    /// Example with hour=4: 03:00 on Wed returns the start of Tue (because Wed's day hasn't started yet);
    /// 05:00 on Wed returns the start of Wed.
    static func logicalDay(for date: Date, calendar: Calendar = .current) -> Date {
        let shifted = calendar.date(byAdding: .hour, value: -hour, to: date) ?? date
        return calendar.startOfDay(for: shifted)
    }

    /// The next instant the daily reset will fire after `date` (local time).
    static func nextReset(after date: Date, calendar: Calendar = .current) -> Date {
        calendar.nextDate(after: date,
                          matching: DateComponents(hour: hour, minute: 0, second: 0),
                          matchingPolicy: .nextTime) ?? date.addingTimeInterval(60 * 60 * 24)
    }
}
