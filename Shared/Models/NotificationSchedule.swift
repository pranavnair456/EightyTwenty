import Foundation
import SwiftData

/// A user-scheduled local notification. Fires silently as a banner at `hour:minute` on each
/// selected weekday. The optional `endHour`/`endMinute` are display-only ("free 12:30–2:30")
/// and never affect when the notification fires.
///
/// This model exists as a deliberate spec override of CLAUDE.md's "no notifications" rule.
/// All notifications it emits MUST be silent (no sound, no haptic, no badge) — see
/// `NotificationScheduler.makeRequest`.
@Model
final class NotificationSchedule {
    @Attribute(.unique) var id: UUID
    var hour: Int
    var minute: Int

    /// Bitmask of selected weekdays. Bit `(Weekday.rawValue - 1)` is set if that day is selected.
    /// Stored as an Int (rather than Codable Data like `Subtask.cadenceData`) because the set is
    /// fixed-size 7 — bitmask is sufficient and keeps SwiftData predicates trivial.
    var weekdaysRaw: Int

    var body: String

    /// Display-only window end. Not used to trigger notifications.
    var endHour: Int?
    var endMinute: Int?

    /// Optional process linkage. Notification title interpolates `pillar.name` when set,
    /// falls back to "EightyTwenty" otherwise. Default `.nullify` rule means deleting a Pillar
    /// leaves the schedule alive with a nil pillar.
    var pillar: Pillar?

    var isEnabled: Bool
    var sortOrder: Int

    init(id: UUID = UUID(),
         hour: Int,
         minute: Int,
         weekdays: Set<Weekday> = [],
         body: String,
         endHour: Int? = nil,
         endMinute: Int? = nil,
         pillar: Pillar? = nil,
         isEnabled: Bool = true,
         sortOrder: Int = 0) {
        self.id = id
        self.hour = hour
        self.minute = minute
        self.weekdaysRaw = Self.encode(weekdays)
        self.body = body
        self.endHour = endHour
        self.endMinute = endMinute
        self.pillar = pillar
        self.isEnabled = isEnabled
        self.sortOrder = sortOrder
    }

    var weekdays: Set<Weekday> {
        get { Self.decode(weekdaysRaw) }
        set { weekdaysRaw = Self.encode(newValue) }
    }

    static func encode(_ days: Set<Weekday>) -> Int {
        days.reduce(0) { $0 | (1 << ($1.rawValue - 1)) }
    }

    static func decode(_ raw: Int) -> Set<Weekday> {
        Set(Weekday.allCases.filter { raw & (1 << ($0.rawValue - 1)) != 0 })
    }
}
