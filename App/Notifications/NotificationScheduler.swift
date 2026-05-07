import Foundation
import SwiftData
import UserNotifications

/// Single owner of pending `UNNotificationRequest`s scheduled by EightyTwenty. Analogous to
/// `SnapshotRecomputer`'s relationship to `WidgetSnapshot` — call `reschedule(in:)` from any
/// state-mutating code path that touches schedules or process names. The function is idempotent:
/// every call removes only requests this app owns (prefix-filter on identifier) and re-adds from
/// current `NotificationSchedule` rows.
///
/// All emitted notifications are silent (no sound, no haptic, no badge, no `.timeSensitive`
/// interruption) — defending the spec's anti-engagement posture even while opting into the
/// notification surface. Do not relax this without an explicit override.
@MainActor
enum NotificationScheduler {

    /// Identifier prefix lets us reclaim only our own pending requests via prefix-filter.
    /// If a future feature adds a second category of local notification, give it a different prefix.
    /// `nonisolated` so the `UNUserNotificationCenterDelegate` (called off-main by the system) can
    /// inspect identifiers without crossing actors.
    nonisolated static let identifierPrefix = "et-schedule-"

    static func reschedule(in context: ModelContext) async {
        let center = UNUserNotificationCenter.current()

        // Tear down only our own pending requests.
        let pending = await center.pendingNotificationRequests()
        let ours = pending.filter { $0.identifier.hasPrefix(identifierPrefix) }.map(\.identifier)
        if !ours.isEmpty {
            center.removePendingNotificationRequests(withIdentifiers: ours)
        }

        // Don't bother re-adding if the user hasn't authorized — they will when they do.
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .authorized else { return }

        let schedules: [NotificationSchedule]
        do {
            schedules = try context.fetch(FetchDescriptor<NotificationSchedule>())
        } catch {
            return
        }

        for schedule in schedules where schedule.isEnabled {
            for weekday in schedule.weekdays {
                let request = makeRequest(for: schedule, weekday: weekday)
                try? await center.add(request)
            }
        }
    }

    /// Returns the resulting authorization status (post-prompt if .notDetermined, current otherwise).
    /// Asks for `.alert` only — never `.sound` or `.badge`.
    static func requestAuthorizationIfNeeded() async -> UNAuthorizationStatus {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        if settings.authorizationStatus == .notDetermined {
            _ = try? await center.requestAuthorization(options: [.alert])
            return await center.notificationSettings().authorizationStatus
        }
        return settings.authorizationStatus
    }

    static func currentAuthorizationStatus() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    /// Build the request for one (schedule, weekday) pair. Pure — no UN center side effects.
    /// Exposed at internal scope so tests can verify the trigger components without hitting
    /// `UNUserNotificationCenter`. `nonisolated` because the function only reads value-type inputs.
    nonisolated static func makeRequest(for schedule: NotificationSchedule, weekday: Weekday) -> UNNotificationRequest {
        var components = DateComponents()
        components.hour = schedule.hour
        components.minute = schedule.minute
        components.weekday = weekday.rawValue
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)

        let content = UNMutableNotificationContent()
        content.title = schedule.pillar?.name ?? "EightyTwenty"
        content.body = schedule.body
        // Deliberately silent. See type-level doc comment.
        content.sound = nil

        return UNNotificationRequest(
            identifier: identifier(scheduleID: schedule.id, weekday: weekday),
            content: content,
            trigger: trigger
        )
    }

    nonisolated static func identifier(scheduleID: UUID, weekday: Weekday) -> String {
        "\(identifierPrefix)\(scheduleID.uuidString)-\(weekday.rawValue)"
    }
}

/// Forwards notification taps to the same posting that widget taps use, satisfying invariant #4.
/// Must be retained — `EightyTwentyApp` holds a strong reference and assigns it to the
/// `UNUserNotificationCenter` delegate during `init`.
final class NotificationTapDelegate: NSObject, UNUserNotificationCenterDelegate {

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let id = response.notification.request.identifier
        if id.hasPrefix(NotificationScheduler.identifierPrefix) {
            DispatchQueue.main.async {
                NotificationCenter.default.post(name: .openEightyTwentyCompletion, object: nil)
            }
        }
        completionHandler()
    }

    /// Fires when a notification arrives while the app is foregrounded. Suppress everything —
    /// the app surface itself is the user's tool, and an in-app banner would be exactly the
    /// engagement-loop the spec rejects.
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([])
    }
}
