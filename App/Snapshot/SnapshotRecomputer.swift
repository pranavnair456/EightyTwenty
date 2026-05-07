import Foundation
import SwiftData
import WidgetKit

enum SnapshotRecomputer {

    /// Recompute the singleton WidgetSnapshot from current model state and reload widget timelines.
    /// Safe to call from any state-mutating code path (subtask toggle, settings edit, app launch, midnight refresh, region change).
    /// `activeLocationID` defaults to whatever RegionMonitor most recently wrote to App Group UserDefaults,
    /// so callers that don't know about location state (toggle handlers, settings editors) still get correct
    /// presence-prompt resolution.
    static func recompute(in context: ModelContext,
                          activeLocationID: UUID? = SharedContainer.currentActiveLocationID(),
                          now: Date = .now,
                          calendar: Calendar = .current) {
        do {
            let snapshot = try fetchOrCreateSnapshot(in: context)

            // Visibility & counts
            let allSubtasks = try context.fetch(FetchDescriptor<Subtask>())
            let dailyKey = PeriodKey.daily(for: now, calendar: calendar)
            let weeklyKey = PeriodKey.weekly(for: now, calendar: calendar)

            // Daily / specific-days subtasks scheduled for today
            let todays = allSubtasks.filter {
                switch $0.cadence {
                case .daily: return true
                case .specificDays(let days): return days.contains(Weekday.from(date: now, calendar: calendar))
                case .weekly: return false
                }
            }
            let dailyTotal = todays.count
            let dailyDone = todays.filter { $0.isCompleted(forPeriodKey: dailyKey) }.count

            // Per-category breakdown for today's daily set. Keyed off the PROCESS's category
            // (each process is tagged Mental/Physical/Social once; subtasks inherit it). A category
            // is omitted entirely when it has no subtask scheduled today — the lock-screen widget
            // hides the row rather than render "0/0". Subtasks whose process has no category yet
            // are excluded from the breakdown but still contribute to the overall daily fraction.
            var byCat: [CategoryCount] = []
            for cat in Category.allCases {
                let inCat = todays.filter { $0.pillar?.category == cat }
                guard !inCat.isEmpty else { continue }
                let done = inCat.filter { $0.isCompleted(forPeriodKey: dailyKey) }.count
                byCat.append(CategoryCount(category: cat, done: done, total: inCat.count))
            }

            // Weekly subtasks for this week
            let weeklySubtasks = allSubtasks.filter { $0.cadence.isWeekly }
            let weeklyTotal = weeklySubtasks.count
            let weeklyDone = weeklySubtasks.filter { $0.isCompleted(forPeriodKey: weeklyKey) }.count
            let pendingPillars: [String] = weeklySubtasks
                .filter { !$0.isCompleted(forPeriodKey: weeklyKey) }
                .compactMap { $0.pillar?.name }
                .reduce(into: [String]()) { acc, name in
                    if !acc.contains(name) { acc.append(name) }
                }

            // Quote and presence are independent now — each populates its own widget.
            let quote = try resolveDailyQuote(in: context, now: now, calendar: calendar)
            let presence = try resolvePresence(in: context, activeLocationID: activeLocationID, now: now, calendar: calendar)

            snapshot.dailyQuote = quote
            snapshot.presencePrompt = presence.text
            snapshot.presenceLocationName = presence.locationName
            snapshot.dailyDoneCount = dailyDone
            snapshot.dailyTotalCount = dailyTotal
            snapshot.dailyByCategory = byCat
            snapshot.weeklyDoneCount = weeklyDone
            snapshot.weeklyTotalCount = weeklyTotal
            snapshot.pendingWeeklyPillarNames = pendingPillars
            snapshot.updatedAt = now

            try context.save()
        } catch {
            // Snapshot is best-effort; widget will show stale data if recompute fails.
            return
        }

        WidgetCenter.shared.reloadAllTimelines()
    }

    private static func fetchOrCreateSnapshot(in context: ModelContext) throws -> WidgetSnapshot {
        let existing = try context.fetch(FetchDescriptor<WidgetSnapshot>())
        if let row = existing.first { return row }
        let row = WidgetSnapshot()
        context.insert(row)
        return row
    }

    private static func resolveDailyQuote(in context: ModelContext,
                                          now: Date,
                                          calendar: Calendar) throws -> String {
        let quotes = try context.fetch(FetchDescriptor<Quote>(sortBy: [SortDescriptor(\.sortOrder)]))
        guard !quotes.isEmpty else { return "" }
        // Quote rotation is anchored to 5 AM Eastern (see QuoteDay), distinct from the 4 AM local
        // completion-period rollover. The widget recomputes this independently per timeline entry,
        // so this snapshot field is best-effort for any in-app surfaces.
        let idx = QuoteDay.dayIndex(for: now) % quotes.count
        return quotes[idx].text
    }

    /// Resolve the presence prompt: prefer the active saved location's prompts; fall back to general
    /// (location-less) prompts; otherwise empty.
    private static func resolvePresence(in context: ModelContext,
                                        activeLocationID: UUID?,
                                        now: Date,
                                        calendar: Calendar) throws -> (text: String, locationName: String?) {
        if let id = activeLocationID {
            let descriptor = FetchDescriptor<SavedLocation>(predicate: #Predicate { $0.id == id })
            if let loc = try context.fetch(descriptor).first, !loc.prompts.isEmpty {
                let sorted = loc.prompts.sorted { $0.sortOrder < $1.sortOrder }
                let idx = daysSinceEpoch(now: now, calendar: calendar) % sorted.count
                return (sorted[idx].text, loc.name)
            }
        }
        // General prompt fallback: LocationPrompts with no associated location.
        let allPrompts = try context.fetch(FetchDescriptor<LocationPrompt>(sortBy: [SortDescriptor(\.sortOrder)]))
        let general = allPrompts.filter { $0.location == nil }
        guard !general.isEmpty else { return ("", nil) }
        let idx = daysSinceEpoch(now: now, calendar: calendar) % general.count
        return (general[idx].text, nil)
    }

    private static func daysSinceEpoch(now: Date, calendar: Calendar) -> Int {
        let epoch = calendar.startOfDay(for: Date(timeIntervalSince1970: 0))
        let today = calendar.startOfDay(for: now)
        let comps = calendar.dateComponents([.day], from: epoch, to: today)
        return max(comps.day ?? 0, 0)
    }
}
