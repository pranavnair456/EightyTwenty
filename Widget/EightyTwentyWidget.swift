import WidgetKit
import SwiftUI

@main
struct EightyTwentyWidgetBundle: WidgetBundle {
    var body: some Widget {
        StatusWidget()
        QuoteWidget()
        PresenceWidget()
    }
}

struct StatusWidget: Widget {
    let kind: String = "EightyTwentyStatusWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: EightyTwentyProvider()) { entry in
            StatusWidgetView(entry: entry)
        }
        .supportedFamilies([.accessoryRectangular])
        .configurationDisplayName("Status")
        .description("Daily and weekly progress on the lock screen.")
    }
}

struct QuoteWidget: Widget {
    let kind: String = "EightyTwentyQuoteWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: EightyTwentyProvider()) { entry in
            QuoteWidgetView(entry: entry)
        }
        .supportedFamilies([.systemMedium])
        .configurationDisplayName("Quote")
        .description("Today's quote, on the home screen.")
    }
}

struct PresenceWidget: Widget {
    let kind: String = "EightyTwentyPresenceWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: EightyTwentyProvider()) { entry in
            PresenceWidgetView(entry: entry)
        }
        .supportedFamilies([.systemMedium])
        .configurationDisplayName("Presence")
        .description("A location-aware prompt, on the home screen.")
    }
}
