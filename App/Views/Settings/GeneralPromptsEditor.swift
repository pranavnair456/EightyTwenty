import SwiftUI
import SwiftData

/// Manages presence prompts that are not tied to any saved location. The Presence widget falls back to these
/// when the user is not inside any monitored region.
struct GeneralPromptsEditor: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \LocationPrompt.sortOrder) private var allPrompts: [LocationPrompt]
    @State private var draft: String = ""
    @State private var editing: LocationPrompt?
    @State private var pendingDeleteOffsets: IndexSet?

    private var generalPrompts: [LocationPrompt] {
        allPrompts.filter { $0.location == nil }
    }

    var body: some View {
        List {
            Section {
                Text("Shown on the Presence widget when you're not at a saved location. Rotates every 3 hours.")
                    .foregroundStyle(.secondary)
                    .font(.footnote)
            }
            Section("Add prompt") {
                TextField("e.g. The work happens when you don't want to do it.",
                          text: $draft, axis: .vertical)
                    .lineLimit(2...4)
                Button {
                    add()
                } label: {
                    Label("Add prompt", systemImage: "plus")
                }
                .disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            Section {
                ForEach(generalPrompts) { p in
                    Button { editing = p } label: {
                        Text(p.text)
                            .foregroundStyle(.primary)
                            .multilineTextAlignment(.leading)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .swipeActions(edge: .trailing, allowsFullSwipe: false) { }
                }
                .onDelete { offsets in pendingDeleteOffsets = offsets }
                .onMove(perform: move)
            } header: {
                HStack {
                    Text("\(generalPrompts.count) presence prompt\(generalPrompts.count == 1 ? "" : "s")")
                    Spacer()
                    if generalPrompts.count < 5 {
                        Text("Aim for 5–10")
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .navigationTitle("Presence Prompts")
        .toolbar { EditButton() }
        .sheet(item: $editing) { prompt in
            PromptEditorSheet(prompt: prompt)
        }
        .alert("Delete prompt?",
               isPresented: Binding(get: { pendingDeleteOffsets != nil },
                                    set: { if !$0 { pendingDeleteOffsets = nil } }),
               presenting: pendingDeleteOffsets) { offsets in
            Button("Delete", role: .destructive) { performDelete(offsets) }
            Button("Cancel", role: .cancel) { }
        }
    }

    private func add() {
        let trimmed = draft.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        let nextOrder = (generalPrompts.map(\.sortOrder).max() ?? -1) + 1
        let p = LocationPrompt(text: trimmed, location: nil, sortOrder: nextOrder)
        context.insert(p)
        try? context.save()
        draft = ""
        SnapshotRecomputer.recompute(in: context)
    }

    private func performDelete(_ offsets: IndexSet) {
        for i in offsets { context.delete(generalPrompts[i]) }
        try? context.save()
        SnapshotRecomputer.recompute(in: context)
    }

    private func move(from source: IndexSet, to destination: Int) {
        var arr = generalPrompts
        arr.move(fromOffsets: source, toOffset: destination)
        for (i, p) in arr.enumerated() { p.sortOrder = i }
        try? context.save()
        SnapshotRecomputer.recompute(in: context)
    }
}

/// Shared edit sheet for LocationPrompt — used by both the general prompts list and the per-location
/// prompts inside LocationDetail. Kept here because GeneralPromptsEditor owns the sheet presentation;
/// LocationsEditor imports this type via module scope.
struct PromptEditorSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Bindable var prompt: LocationPrompt
    @State private var text: String = ""

    var body: some View {
        NavigationStack {
            Form {
                TextField("Prompt", text: $text, axis: .vertical)
                    .lineLimit(2...10)
            }
            .navigationTitle("Edit prompt")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Save") { save() }
                        .disabled(text.trimmingCharacters(in: .whitespaces).isEmpty)
                }
            }
            .onAppear { text = prompt.text }
        }
    }

    private func save() {
        prompt.text = text.trimmingCharacters(in: .whitespaces)
        try? context.save()
        SnapshotRecomputer.recompute(in: context)
        dismiss()
    }
}
