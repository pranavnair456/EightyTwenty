import Foundation
import SwiftData

enum SharedContainer {

    static let appGroupID = "group.com.pranavnair.eightytwenty"

    /// UserDefaults inside the App Group, shared between app and widget. Used for state that's too small or too
    /// often-changed to deserve a SwiftData column — currently just `activeLocationID`.
    static var sharedDefaults: UserDefaults? {
        UserDefaults(suiteName: appGroupID)
    }

    static let activeLocationIDKey = "activeLocationID"

    static func currentActiveLocationID() -> UUID? {
        guard let raw = sharedDefaults?.string(forKey: activeLocationIDKey) else { return nil }
        return UUID(uuidString: raw)
    }

    static func setActiveLocationID(_ id: UUID?) {
        if let id {
            sharedDefaults?.set(id.uuidString, forKey: activeLocationIDKey)
        } else {
            sharedDefaults?.removeObject(forKey: activeLocationIDKey)
        }
    }

    static let allModels: [any PersistentModel.Type] = [
        Pillar.self,
        Subtask.self,
        Completion.self,
        Quote.self,
        SavedLocation.self,
        LocationPrompt.self,
        NotificationSchedule.self,
        WidgetSnapshot.self,
    ]

    /// Build the shared `ModelContainer`. App and widget both call this; they end up reading the same SQLite file
    /// inside the App Group container managed by SwiftData.
    ///
    /// If the App Group entitlement isn't applied at runtime (e.g. unsigned simulator builds), falls back to the
    /// default per-app container so the app still runs. The widget won't share data in that fallback case —
    /// run a properly signed build to exercise the widget surface.
    ///
    /// If the schema fails to migrate (e.g. on app updates that change @Model definitions in non-trivially-
    /// migratable ways), the existing store is wiped and a fresh one created. This loses all user data —
    /// acceptable for a single-user personal app where re-setup takes a few minutes, and beats a crash loop.
    /// Read-only callers (the widget) never wipe — they just propagate the failure and the widget renders empty.
    static func makeContainer(readOnly: Bool = false) throws -> ModelContainer {
        do {
            return try buildContainer(readOnly: readOnly)
        } catch {
            if readOnly { throw error }
            // App-side: nuke and retry. The widget will succeed afterwards because the store is now clean.
            wipeStoreFiles()
            return try buildContainer(readOnly: readOnly)
        }
    }

    private static func buildContainer(readOnly: Bool) throws -> ModelContainer {
        let schema = Schema(allModels)
        let config: ModelConfiguration = hasAppGroupEntitlement
            ? ModelConfiguration(schema: schema,
                                 isStoredInMemoryOnly: false,
                                 allowsSave: !readOnly,
                                 groupContainer: .identifier(appGroupID),
                                 cloudKitDatabase: .none)
            : ModelConfiguration(schema: schema,
                                 isStoredInMemoryOnly: false,
                                 allowsSave: !readOnly,
                                 cloudKitDatabase: .none)
        return try ModelContainer(for: schema, configurations: [config])
    }

    /// Delete the SwiftData store files inside the App Group container. SwiftData uses SQLite with WAL mode,
    /// so we wipe the .store, .store-shm, and .store-wal sidecars together.
    private static func wipeStoreFiles() {
        guard let groupURL = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID) else { return }
        let appSupport = groupURL.appendingPathComponent("Library/Application Support", isDirectory: true)
        let candidates = ["default.store", "default.store-shm", "default.store-wal"]
        for name in candidates {
            let url = appSupport.appendingPathComponent(name)
            try? FileManager.default.removeItem(at: url)
        }
    }

    private static var hasAppGroupEntitlement: Bool {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: appGroupID) != nil
    }
}
