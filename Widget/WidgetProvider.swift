import Foundation
import WidgetKit
import SwiftData

struct EightyTwentyProvider: TimelineProvider {

    /// General presence prompts rotate every this many hours when the user isn't at a saved location.
    static let generalRotationHours = 3

    func placeholder(in context: Context) -> EightyTwentyEntry {
        .placeholder
    }

    func getSnapshot(in context: Context, completion: @escaping (EightyTwentyEntry) -> Void) {
        completion(buildEntries(now: .now).first ?? .empty)
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<EightyTwentyEntry>) -> Void) {
        let now = Date()
        let entries = buildEntries(now: now)
        // Reload at whichever rollover comes first: 4 AM local (completion-period rollover) or
        // 5 AM Eastern (quote rollover). Either boundary needs a fresh timeline.
        let nextDailyReset = DailyReset.nextReset(after: now)
        let nextQuoteReset = QuoteDay.nextReset(after: now)
        let earliestReload = min(nextDailyReset, nextQuoteReset)
        completion(Timeline(entries: entries, policy: .after(earliestReload)))
    }

    /// Build the timeline. Entries are spaced 3h apart for the next 24h, plus an extra entry exactly
    /// at the next 5 AM Eastern rollover so the daily quote visibly transitions at that instant.
    ///
    /// Each entry computes its own `dailyQuote` from the Quote pool using `QuoteDay.dayIndex(for:)`.
    /// We don't read `WidgetSnapshot.dailyQuote` for this — the snapshot is only refreshed when the
    /// app does something, and the user wants the quote to roll over at 5 AM EST regardless of app
    /// activity. Presence prompts rotate per-slot through the general (location-less) prompt pool
    /// when the user isn't inside any saved region.
    private func buildEntries(now: Date) -> [EightyTwentyEntry] {
        guard
            let container = try? SharedContainer.makeContainer(readOnly: true)
        else {
            return [.empty]
        }
        let context = ModelContext(container)
        guard let snapshot = readSnapshot(from: context) else { return [.empty] }

        let isAtSavedLocation = !(snapshot.presenceLocationName ?? "").isEmpty
        let savedPrompt = snapshot.presencePrompt
        let savedLocationName = snapshot.presenceLocationName

        let general: [String] = isAtSavedLocation ? [] : fetchGeneralPromptTexts(in: context)
        let quoteTexts: [String] = fetchQuoteTexts(in: context)

        let slotSeconds = TimeInterval(Self.generalRotationHours * 3600)
        let totalSlots = max(1, 24 / Self.generalRotationHours)

        let baseDates: [Date] = (0..<totalSlots).map { offset in
            now.addingTimeInterval(Double(offset) * slotSeconds)
        }

        // Anchor the 5 AM EST transition by inserting an entry exactly at next reset, if it falls
        // within the timeline window. Sort all dates so iOS displays them in the correct order.
        let nextQuoteReset = QuoteDay.nextReset(after: now)
        let withinWindow = nextQuoteReset.timeIntervalSince(now) <= slotSeconds * Double(totalSlots)
        let allDates = (withinWindow ? baseDates + [nextQuoteReset] : baseDates).sorted()

        return allDates.map { slotTime in
            let presence: (text: String, name: String?) = {
                if isAtSavedLocation {
                    return (savedPrompt, savedLocationName)
                }
                if !general.isEmpty {
                    let slotIndex = Int(slotTime.timeIntervalSinceReferenceDate / slotSeconds)
                    let idx = ((slotIndex % general.count) + general.count) % general.count
                    return (general[idx], nil)
                }
                return ("", nil)
            }()

            let quoteText: String = {
                guard !quoteTexts.isEmpty else { return "" }
                return quoteTexts[QuoteDay.dayIndex(for: slotTime) % quoteTexts.count]
            }()

            return EightyTwentyEntry(
                date: slotTime,
                dailyQuote: quoteText,
                presencePrompt: presence.text,
                presenceLocationName: presence.name,
                dailyDone: snapshot.dailyDoneCount,
                dailyTotal: snapshot.dailyTotalCount,
                weeklyDone: snapshot.weeklyDoneCount,
                weeklyTotal: snapshot.weeklyTotalCount,
                categoryCounts: snapshot.dailyByCategory
            )
        }
    }

    private func readSnapshot(from context: ModelContext) -> WidgetSnapshot? {
        let descriptor = FetchDescriptor<WidgetSnapshot>()
        return (try? context.fetch(descriptor))?.first
    }

    private func fetchGeneralPromptTexts(in context: ModelContext) -> [String] {
        let descriptor = FetchDescriptor<LocationPrompt>(sortBy: [SortDescriptor(\.sortOrder)])
        let all = (try? context.fetch(descriptor)) ?? []
        return all.filter { $0.location == nil }.map(\.text)
    }

    private func fetchQuoteTexts(in context: ModelContext) -> [String] {
        let descriptor = FetchDescriptor<Quote>(sortBy: [SortDescriptor(\.sortOrder)])
        return ((try? context.fetch(descriptor)) ?? []).map(\.text)
    }
}
