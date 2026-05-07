import SwiftUI
import SwiftData

/// Used standalone in Settings; presents its own nav title and toolbar.
struct PillarsEditor: View {
    var body: some View {
        PillarsEditorContent()
            .navigationTitle("Processes")
            .toolbar { EditButton() }
    }
}

/// Content-only version used by FirstLaunchFlow (which provides its own chrome).
struct PillarsEditorContent: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Pillar.sortOrder) private var pillars: [Pillar]
    @State private var addingProcessName: String = ""
    @State private var addingProcessCategory: Category? = nil
    @State private var subtaskTarget: Pillar?

    @State private var pendingPillarDelete: Pillar?
    @State private var pendingSubtaskDelete: PendingSubtaskDelete?

    /// Carries the pillar + its resolved subtask offsets across the swipe-to-delete → confirmation → perform flow.
    struct PendingSubtaskDelete: Identifiable {
        let id = UUID()
        let pillar: Pillar
        let offsets: IndexSet
    }

    var body: some View {
        List {
            Section("Add process") {
                TextField("Process name", text: $addingProcessName)
                HStack(spacing: 8) {
                    ForEach(Category.allCases) { cat in
                        CategoryChoiceButton(
                            category: cat,
                            isSelected: addingProcessCategory == cat
                        ) {
                            addingProcessCategory = cat
                        }
                    }
                }
                .padding(.vertical, 4)
                Button {
                    addProcess()
                } label: {
                    Label("Add process", systemImage: "plus")
                }
                .disabled(addingProcessName.trimmingCharacters(in: .whitespaces).isEmpty
                          || addingProcessCategory == nil)
            }

            ForEach(Category.allCases) { cat in
                let inCat = pillars.filter { $0.category == cat }
                if !inCat.isEmpty {
                    Section(cat.displayName) {
                        ForEach(inCat) { pillar in
                            processDisclosure(pillar)
                                .swipeActions(edge: .trailing, allowsFullSwipe: false) { }
                        }
                        .onDelete { offsets in
                            if let first = offsets.first { pendingPillarDelete = inCat[first] }
                        }
                        .onMove { source, destination in
                            reorderPillars(in: inCat, from: source, to: destination)
                        }
                    }
                }
            }

            let uncategorized = pillars.filter { $0.category == nil }
            if !uncategorized.isEmpty {
                Section("Uncategorized") {
                    ForEach(uncategorized) { pillar in
                        processDisclosure(pillar)
                            .swipeActions(edge: .trailing, allowsFullSwipe: false) { }
                    }
                    .onDelete { offsets in
                        if let first = offsets.first { pendingPillarDelete = uncategorized[first] }
                    }
                    .onMove { source, destination in
                        reorderPillars(in: uncategorized, from: source, to: destination)
                    }
                }
            }
        }
        .sheet(item: $subtaskTarget) { pillar in
            NavigationStack {
                SubtaskEditor(existing: nil, defaultPillar: pillar)
            }
        }
        .alert("Delete \"\(pendingPillarDelete?.name ?? "")\"?",
               isPresented: Binding(get: { pendingPillarDelete != nil },
                                    set: { if !$0 { pendingPillarDelete = nil } }),
               presenting: pendingPillarDelete) { pillar in
            Button("Delete", role: .destructive) { performPillarDelete(pillar) }
            Button("Cancel", role: .cancel) { }
        } message: { pillar in
            if pillar.subtasks.isEmpty {
                Text("This process will be removed.")
            } else {
                Text("Also removes \(pillar.subtasks.count) subtask\(pillar.subtasks.count == 1 ? "" : "s").")
            }
        }
        .alert("Delete subtask?",
               isPresented: Binding(get: { pendingSubtaskDelete != nil },
                                    set: { if !$0 { pendingSubtaskDelete = nil } }),
               presenting: pendingSubtaskDelete) { pending in
            Button("Delete", role: .destructive) {
                performSubtaskDelete(in: pending.pillar, offsets: pending.offsets)
            }
            Button("Cancel", role: .cancel) { }
        }
    }

    @ViewBuilder
    private func processDisclosure(_ pillar: Pillar) -> some View {
        DisclosureGroup {
            // Category re-edit
            Picker("Category", selection: Binding(
                get: { pillar.category },
                set: { newValue in
                    pillar.category = newValue
                    try? context.save()
                    SnapshotRecomputer.recompute(in: context)
                })) {
                Text("None").tag(Category?.none)
                ForEach(Category.allCases) { cat in
                    Text(cat.displayName).tag(Category?.some(cat))
                }
            }

            ForEach(pillar.subtasks.sorted { $0.sortOrder < $1.sortOrder }) { st in
                // Closure-form NavigationLink: avoids the iOS bug where value-based links inside a
                // DisclosureGroup-in-a-List render a stale destination and require a back-and-forth
                // to show the right view.
                NavigationLink {
                    SubtaskEditor(existing: st)
                } label: {
                    SubtaskRowSummary(subtask: st)
                }
                .swipeActions(edge: .trailing, allowsFullSwipe: false) { }
            }
            .onDelete { offsets in
                pendingSubtaskDelete = PendingSubtaskDelete(pillar: pillar, offsets: offsets)
            }

            Button {
                subtaskTarget = pillar
            } label: {
                Label("Add subtask", systemImage: "plus")
            }
        } label: {
            HStack {
                Text(pillar.name)
                Spacer()
                Text("\(pillar.subtasks.count)")
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
        }
    }

    private func addProcess() {
        let name = addingProcessName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty, let category = addingProcessCategory else { return }
        let nextOrder = (pillars.map(\.sortOrder).max() ?? -1) + 1
        let p = Pillar(name: name, sortOrder: nextOrder, category: category)
        context.insert(p)
        try? context.save()
        addingProcessName = ""
        addingProcessCategory = nil
        SnapshotRecomputer.recompute(in: context)
    }

    private func performSubtaskDelete(in pillar: Pillar, offsets: IndexSet) {
        let sorted = pillar.subtasks.sorted { $0.sortOrder < $1.sortOrder }
        for i in offsets { context.delete(sorted[i]) }
        try? context.save()
        SnapshotRecomputer.recompute(in: context)
    }

    private func performPillarDelete(_ pillar: Pillar) {
        context.delete(pillar)
        try? context.save()
        SnapshotRecomputer.recompute(in: context)
        // Schedules linked to this pillar had their `pillar` nullified by SwiftData's default
        // delete rule. Re-emit pending notifications so the title falls back to "EightyTwenty".
        Task { await NotificationScheduler.reschedule(in: context) }
    }

    /// Reorder pillars within a single category section. Cross-category drag isn't supported by
    /// `.onMove` on a sectioned List — the user re-categorizes via the Picker inside the disclosure.
    /// Strategy: apply the move to the section's local array, then rebuild the global pillar order
    /// by walking `pillars` and substituting the reordered section items in-place where section
    /// entries appear. Non-section pillars keep their relative positions.
    private func reorderPillars(in section: [Pillar], from source: IndexSet, to destination: Int) {
        var movedSection = section
        movedSection.move(fromOffsets: source, toOffset: destination)
        let sectionIDs = Set(section.map { $0.id })
        var sectionIter = movedSection.makeIterator()
        var merged: [Pillar] = []
        for p in pillars {
            if sectionIDs.contains(p.id), let next = sectionIter.next() {
                merged.append(next)
            } else if !sectionIDs.contains(p.id) {
                merged.append(p)
            }
        }
        for (i, p) in merged.enumerated() { p.sortOrder = i }
        try? context.save()
        SnapshotRecomputer.recompute(in: context)
    }
}

private struct SubtaskRowSummary: View {
    let subtask: Subtask
    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(subtask.name)
            Text(subtask.cadence.displayName)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
}

/// Three equally-sized choice buttons for the process category picker. A chunkier, more
/// tappable alternative to a segmented picker — and unlike a segmented `Picker` bound to an
/// optional, this naturally shows an "unselected" state before the user picks.
private struct CategoryChoiceButton: View {
    let category: Category
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(category.displayName)
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity, minHeight: 36)
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .fill(isSelected ? Color.green : Color.clear)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8)
                        .stroke(Color.secondary.opacity(0.4), lineWidth: 1)
                )
                .foregroundStyle(isSelected ? Color.white : Color.primary)
        }
        .buttonStyle(.plain)
    }
}
