import SwiftUI
import SwiftData

struct CompletionScreen: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Pillar.sortOrder) private var pillars: [Pillar]
    @State private var showSettings = false

    var body: some View {
        NavigationStack {
            List {
                ForEach(pillars) { pillar in
                    let visible = pillar.subtasks
                        .filter { scheduledToday($0) }
                        .sorted { $0.sortOrder < $1.sortOrder }
                    if !visible.isEmpty {
                        Section(pillar.name) {
                            ForEach(visible) { subtask in
                                SubtaskRow(subtask: subtask)
                            }
                        }
                    }
                }
                if hasNothingScheduled {
                    Section {
                        Text("Nothing scheduled today.")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .listStyle(.plain)
            .navigationTitle("Today")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { showSettings = true } label: {
                        Image(systemName: "gear")
                    }
                }
            }
            .sheet(isPresented: $showSettings) {
                SettingsRoot()
            }
            .onReceive(NotificationCenter.default.publisher(for: .openEightyTwentyCompletion)) { _ in
                showSettings = false
            }
        }
    }

    /// A subtask appears today if its cadence is .daily, or .specificDays containing today's
    /// logical weekday. Weekly-cadence subtasks are not shown on this screen.
    private func scheduledToday(_ subtask: Subtask) -> Bool {
        switch subtask.cadence {
        case .daily:
            return true
        case .specificDays(let days):
            let logical = DailyReset.logicalDay(for: .now)
            return days.contains(Weekday.from(date: logical))
        case .weekly:
            return false
        }
    }

    private var hasNothingScheduled: Bool {
        pillars.allSatisfy { p in
            p.subtasks.allSatisfy { !scheduledToday($0) }
        }
    }
}

private struct SubtaskRow: View {
    @Environment(\.modelContext) private var context
    @Bindable var subtask: Subtask

    /// SwiftData's inverse-relationship cache propagates DELETIONS to the loaded subtask's
    /// `completions` array (so unchecking re-renders fine) but not always INSERTIONS (so checking
    /// stays visually unchanged until the next external query). Bumping this token after every toggle
    /// forces the body to re-evaluate, which re-reads the relationship and now picks up the new row.
    @State private var refreshToken: Int = 0

    private var todayKey: String { subtask.currentPeriodKey() }

    private var doneCompletion: Completion? {
        subtask.completions.first(where: { $0.periodKey == todayKey })
    }

    private var isDone: Bool { doneCompletion != nil }

    var body: some View {
        // Read refreshToken so SwiftUI tracks it as a dependency.
        let _ = refreshToken
        return HStack(spacing: 12) {
            Image(systemName: isDone ? "checkmark.square" : "square")
                .font(.title3)
                .foregroundStyle(isDone ? .green : .primary)
            Text(subtask.name)
                .strikethrough(isDone, color: .green)
                .foregroundStyle(isDone ? .secondary : .primary)
            Spacer()
        }
        .contentShape(Rectangle())
        .onTapGesture { toggle() }
    }

    private func toggle() {
        if let existing = doneCompletion {
            context.delete(existing)
        } else {
            let completion = Completion(periodKey: todayKey)
            context.insert(completion)
            completion.subtask = subtask
        }
        try? context.save()
        SnapshotRecomputer.recompute(in: context)
        refreshToken &+= 1
    }
}
