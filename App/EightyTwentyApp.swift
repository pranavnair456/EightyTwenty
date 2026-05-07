import SwiftUI
import SwiftData
import UserNotifications

@main
struct EightyTwentyApp: App {

    let container: ModelContainer

    /// Retained so its delegate registration on `UNUserNotificationCenter` survives. Otherwise
    /// taps on scheduled notifications wouldn't route to the completion screen.
    private let notificationTapDelegate = NotificationTapDelegate()

    init() {
        do {
            self.container = try SharedContainer.makeContainer()
        } catch {
            fatalError("Failed to open shared SwiftData store: \(error)")
        }
        UNUserNotificationCenter.current().delegate = notificationTapDelegate
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .preferredColorScheme(.dark)
                .onOpenURL { url in
                    if url.scheme == "eightytwenty" {
                        NotificationCenter.default.post(name: .openEightyTwentyCompletion, object: nil)
                    }
                }
                .task {
                    // Wait until the user has finished first-launch before requesting Always location.
                    // Asking before they've defined any SavedLocations would be jarring.
                    let hasCompletedFirstLaunch = UserDefaults.standard.bool(forKey: "hasCompletedFirstLaunch")
                    if hasCompletedFirstLaunch {
                        RegionMonitor.shared.start(container: container)
                    }
                    // Re-sync pending notifications on every launch (covers iOS-pruned requests
                    // and post-revoke states). Cheap idempotent call.
                    await NotificationScheduler.reschedule(in: ModelContext(container))
                }
        }
        .modelContainer(container)
    }
}
