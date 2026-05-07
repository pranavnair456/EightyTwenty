import SwiftUI

struct SettingsRoot: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                NavigationLink("Processes & subtasks") { PillarsEditor() }
                NavigationLink("Daily Quotes")         { QuotePoolEditor() }
                NavigationLink("Presence Prompts")     { GeneralPromptsEditor() }
                NavigationLink("Notifications")        { NotificationsEditor() }
                NavigationLink("Locations")            { LocationsEditor() }
                NavigationLink("Device setup")         { SetupHelp() }
            }
            .navigationTitle("Settings")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

private struct SetupHelp: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {

                section(
                    title: "Focus mode",
                    intro: "This app's effectiveness depends on the lock screen being quiet. iOS Focus mode is what gets you there. Apple doesn't let an app configure Focus for itself — it's a one-time manual setup, ~3 minutes."
                ) {
                    bullet("Open iOS Settings → Focus → Personal (or create a new Focus).")
                    bullet("Under \"Allow Notifications\", allow no apps. Apps under \"Silence Notifications\" should be everything.")
                    bullet("Under \"Allow People\", allow calls from your starred contacts only.")
                    bullet("Bind this Focus to the wallpaper that has the EightyTwenty widget on it, or set it on a schedule, or just leave it always on.")
                }

                section(
                    title: "Lock screen widget",
                    intro: "Status — daily fraction + per-category breakdown + weekly fraction. Sits below the clock."
                ) {
                    bullet("Lock the phone, then wake it (don't unlock).")
                    bullet("Long-press anywhere on the lock screen → Customize → Lock Screen.")
                    bullet("Tap the rectangular widget area below the clock.")
                    bullet("In the gallery, scroll to EightyTwenty → tap → tap the rectangular preview.")
                    bullet("Done → Done.")
                }

                section(
                    title: "Home screen widgets",
                    intro: "Two medium widgets: Quote (the day's anchor line) and Presence (a context prompt that switches based on where you are)."
                ) {
                    bullet("Long-press an empty area on a home screen → tap + (top-left).")
                    bullet("Search \"EightyTwenty\".")
                    bullet("Pick Quote → swipe to the medium size → Add Widget.")
                    bullet("Repeat for Presence.")
                    bullet("Both widgets tap-open into today's completion list, same as the lock screen widget.")
                }

            }
            .padding()
        }
        .navigationTitle("Device setup")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private func section(title: String, intro: String, @ViewBuilder _ bullets: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.headline)
            Text(intro)
                .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 6) {
                bullets()
            }
            .padding(.top, 4)
        }
    }

    private func bullet(_ text: String) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Text("•")
                .foregroundStyle(.secondary)
            Text(text)
                .foregroundStyle(.primary)
        }
    }
}
