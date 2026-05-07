import SwiftUI
import WidgetKit
import AppIntents

/// Lock-screen accessoryRectangular.
/// One row per category that has at least one subtask scheduled today, stacked vertically:
///   Mental    x/y
///   Physical  x/y
///   Social    x/y
/// Categories with no subtask scheduled today are omitted entirely (no "0/0" rows). Order follows
/// `Category.allCases`. The x/y fraction is tinted green; the lock screen's vibrant rendering may
/// dim that to a soft green-grey, which is acceptable.
struct StatusWidgetView: View {
    let entry: EightyTwentyEntry

    var body: some View {
        Button(intent: OpenCompletionIntent()) {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(entry.categoryCounts, id: \.category) { count in
                    categoryRow(count)
                }
            }
            .font(.caption2)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        }
        .buttonStyle(.plain)
        .containerBackground(.clear, for: .widget)
        .widgetURL(URL(string: "eightytwenty://complete"))
    }

    private func categoryRow(_ count: CategoryCount) -> some View {
        HStack(spacing: 6) {
            Text(count.category.displayName)
            Text("\(count.done)/\(count.total)")
                .foregroundColor(.green)
                .fontWeight(.semibold)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }
}
