import SwiftUI
import WidgetKit
import AppIntents

/// Home-screen systemMedium. Shows the current presence prompt with an optional small location label in the
/// top-left when at a saved location.
struct PresenceWidgetView: View {
    let entry: EightyTwentyEntry

    var body: some View {
        Button(intent: OpenCompletionIntent()) {
            VStack(alignment: .leading, spacing: 0) {
                if let name = entry.presenceLocationName, !name.isEmpty {
                    Text(name.uppercased())
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.white.opacity(0.5))
                        .tracking(1.5)
                }
                Spacer(minLength: 0)
                ViewThatFits(in: .vertical) {
                    Text(entry.presencePrompt).font(.callout)
                    Text(entry.presencePrompt).font(.subheadline)
                    Text(entry.presencePrompt).font(.footnote)
                    Text(entry.presencePrompt).font(.caption)
                    Text(entry.presencePrompt).font(.caption2)
                }
                .foregroundStyle(.white)
                .multilineTextAlignment(.leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                Spacer(minLength: 0)
            }
            .padding(16)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .buttonStyle(.plain)
        .containerBackground(Color.black, for: .widget)
        .widgetURL(URL(string: "eightytwenty://complete"))
    }
}
