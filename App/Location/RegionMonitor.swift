import Foundation
import CoreLocation
import SwiftData
import WidgetKit

/// Wraps CLLocationManager region monitoring. Holds a reference to the shared ModelContainer so it can resolve
/// region identifiers to SavedLocation records on enter/exit events.
///
/// Lifecycle: `start()` is called from EightyTwentyApp once per app launch *after* the user has finished the
/// first-launch flow. From then on, the monitor keeps its registered CLCircularRegions in sync with the
/// SavedLocation table by listening for SwiftData persistence notifications.
@MainActor
final class RegionMonitor: NSObject {

    static let shared = RegionMonitor()

    private let manager: CLLocationManager
    private var container: ModelContainer?
    private var contextNotificationToken: NSObjectProtocol?

    private override init() {
        self.manager = CLLocationManager()
        super.init()
        self.manager.delegate = self
        self.manager.allowsBackgroundLocationUpdates = false
        self.manager.pausesLocationUpdatesAutomatically = true
    }

    func start(container: ModelContainer) {
        self.container = container

        // Request Always so region monitoring works in the background.
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestAlwaysAuthorization()
        case .authorizedWhenInUse:
            // Upgrade prompt — iOS will show the "Change to Always" dialog.
            manager.requestAlwaysAuthorization()
        case .authorizedAlways:
            syncRegions()
        case .denied, .restricted:
            break
        @unknown default:
            break
        }

        // Re-sync whenever SavedLocations change. The notification fires on any context save in the app.
        contextNotificationToken = NotificationCenter.default.addObserver(
            forName: ModelContext.didSave,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.syncRegions() }
        }
    }

    /// Reload the set of monitored regions to match the current SavedLocation rows. Capped at 20 (CL's per-app
    /// limit). Called on app launch (post-permission) and after any SwiftData save.
    func syncRegions() {
        guard manager.authorizationStatus == .authorizedAlways,
              let container = container else { return }

        let context = ModelContext(container)
        let locations: [SavedLocation]
        do {
            locations = try context.fetch(FetchDescriptor<SavedLocation>())
        } catch {
            return
        }

        let desired = locations
            .prefix(20)
            .map { (id: $0.id.uuidString,
                    region: CLCircularRegion(
                        center: CLLocationCoordinate2D(latitude: $0.latitude, longitude: $0.longitude),
                        radius: $0.radiusMeters,
                        identifier: $0.id.uuidString)) }

        // Stop monitoring regions that no longer exist or whose params changed.
        let desiredIDs = Set(desired.map(\.id))
        for monitored in manager.monitoredRegions {
            if !desiredIDs.contains(monitored.identifier) {
                manager.stopMonitoring(for: monitored)
            }
        }

        // Start monitoring desired regions (re-registering existing ones is a no-op-ish refresh).
        for entry in desired {
            entry.region.notifyOnEntry = true
            entry.region.notifyOnExit = true
            manager.startMonitoring(for: entry.region)
        }

        // If the user deleted the location they were currently inside, clear the active state.
        if let active = SharedContainer.currentActiveLocationID(),
           !desiredIDs.contains(active.uuidString) {
            SharedContainer.setActiveLocationID(nil)
            recomputeAndReload()
        }
    }

    private func recomputeAndReload() {
        guard let container = container else { return }
        let ctx = ModelContext(container)
        SnapshotRecomputer.recompute(in: ctx)
        // recompute already calls WidgetCenter.shared.reloadAllTimelines()
    }
}

// MARK: - CLLocationManagerDelegate

extension RegionMonitor: CLLocationManagerDelegate {

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        Task { @MainActor in
            if status == .authorizedAlways {
                self.syncRegions()
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didEnterRegion region: CLRegion) {
        guard let uuid = UUID(uuidString: region.identifier) else { return }
        Task { @MainActor in
            SharedContainer.setActiveLocationID(uuid)
            self.recomputeAndReload()
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didExitRegion region: CLRegion) {
        guard let uuid = UUID(uuidString: region.identifier) else { return }
        Task { @MainActor in
            // Only clear if this is the currently-active region (avoid races where exit fires for a stale region).
            if SharedContainer.currentActiveLocationID() == uuid {
                SharedContainer.setActiveLocationID(nil)
                self.recomputeAndReload()
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager,
                                     monitoringDidFailFor region: CLRegion?,
                                     withError error: Error) {
        // Best-effort. Common cause: too many regions registered (>20) or invalid coordinate.
    }
}
