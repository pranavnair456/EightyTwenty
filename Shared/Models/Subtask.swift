import Foundation
import SwiftData

@Model
final class Subtask {
    @Attribute(.unique) var id: UUID
    var name: String
    private var categoryRaw: String
    private var cadenceData: Data
    var pillar: Pillar?
    var sortOrder: Int

    @Relationship(deleteRule: .cascade, inverse: \Completion.subtask)
    var completions: [Completion] = []

    init(id: UUID = UUID(),
         name: String,
         category: Category,
         cadence: Cadence,
         pillar: Pillar?,
         sortOrder: Int = 0) {
        self.id = id
        self.name = name
        self.categoryRaw = category.rawValue
        self.cadenceData = (try? JSONEncoder().encode(cadence)) ?? Data()
        self.pillar = pillar
        self.sortOrder = sortOrder
    }

    var category: Category {
        get { Category(rawValue: categoryRaw) ?? .mental }
        set { categoryRaw = newValue.rawValue }
    }

    var cadence: Cadence {
        get { (try? JSONDecoder().decode(Cadence.self, from: cadenceData)) ?? .daily }
        set { cadenceData = (try? JSONEncoder().encode(newValue)) ?? Data() }
    }

    /// Whether this subtask should appear in today's completion list. Routes the date through
    /// DailyReset.logicalDay so the 4 AM rollover applies uniformly.
    func isVisibleToday(now: Date = .now, calendar: Calendar = .current) -> Bool {
        switch cadence {
        case .daily:
            return true
        case .specificDays(let days):
            let logical = DailyReset.logicalDay(for: now, calendar: calendar)
            return days.contains(Weekday.from(date: logical, calendar: calendar))
        case .weekly:
            return !isCompleted(forPeriodKey: PeriodKey.weekly(for: now, calendar: calendar))
        }
    }

    /// Period key for *today's* completion bucket.
    func currentPeriodKey(now: Date = .now, calendar: Calendar = .current) -> String {
        switch cadence {
        case .daily, .specificDays:
            return PeriodKey.daily(for: now, calendar: calendar)
        case .weekly:
            return PeriodKey.weekly(for: now, calendar: calendar)
        }
    }

    func isCompleted(forPeriodKey key: String) -> Bool {
        completions.contains(where: { $0.periodKey == key })
    }
}
