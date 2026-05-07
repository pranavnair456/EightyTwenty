import Foundation
import WidgetKit

/// One entry shape feeds all three widgets. Each view picks the fields it needs and ignores the rest.
struct EightyTwentyEntry: TimelineEntry {
    let date: Date
    let dailyQuote: String
    let presencePrompt: String
    let presenceLocationName: String?

    // Raw status fields the lock-screen Status widget renders directly.
    let dailyDone: Int
    let dailyTotal: Int
    let weeklyDone: Int
    let weeklyTotal: Int
    let categoryCounts: [CategoryCount]

    static let placeholder = EightyTwentyEntry(
        date: .now,
        dailyQuote: "EightyTwenty",
        presencePrompt: "",
        presenceLocationName: nil,
        dailyDone: 0,
        dailyTotal: 0,
        weeklyDone: 0,
        weeklyTotal: 0,
        categoryCounts: []
    )

    static let empty = EightyTwentyEntry(
        date: .now,
        dailyQuote: "",
        presencePrompt: "",
        presenceLocationName: nil,
        dailyDone: 0,
        dailyTotal: 0,
        weeklyDone: 0,
        weeklyTotal: 0,
        categoryCounts: []
    )
}
