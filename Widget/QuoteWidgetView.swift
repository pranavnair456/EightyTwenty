import SwiftUI
import WidgetKit
import AppIntents

/// Home-screen systemMedium. Quote display sized for the half-height widget — slightly tighter font and
/// padding than the large variant to keep the text legible across the available rows.
struct QuoteWidgetView: View {
    let entry: EightyTwentyEntry

    var body: some View {
        Button(intent: OpenCompletionIntent()) {
            VStack {
                Spacer(minLength: 0)
                ViewThatFits(in: .vertical) {
                    Text(entry.dailyQuote).font(.callout)
                    Text(entry.dailyQuote).font(.subheadline)
                    Text(entry.dailyQuote).font(.footnote)
                    Text(entry.dailyQuote).font(.caption)
                    Text(entry.dailyQuote).font(.caption2)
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
