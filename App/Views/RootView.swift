import SwiftUI
import SwiftData

struct RootView: View {
    @AppStorage("hasCompletedFirstLaunch") private var hasCompletedFirstLaunch: Bool = false
    @Query(sort: \Pillar.sortOrder) private var pillars: [Pillar]

    var body: some View {
        // First-launch flow stays up until the user explicitly taps "Done".
        // Gating on `pillars.isEmpty` alone would swap views mid-setup the moment they add their first pillar.
        if !hasCompletedFirstLaunch {
            FirstLaunchFlow(onFinish: { hasCompletedFirstLaunch = true })
        } else if pillars.isEmpty {
            // Defensive: user finished first launch then deleted everything. Walk them back through.
            FirstLaunchFlow(onFinish: { hasCompletedFirstLaunch = true })
        } else {
            CompletionScreen()
        }
    }
}
