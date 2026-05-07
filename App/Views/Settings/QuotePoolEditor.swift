import SwiftUI
import SwiftData

struct QuotePoolEditor: View {
    var body: some View {
        QuotePoolEditorContent()
            .navigationTitle("Daily Quotes")
            .toolbar { EditButton() }
    }
}

struct QuotePoolEditorContent: View {
    @Environment(\.modelContext) private var context
    @Query(sort: \Quote.sortOrder) private var quotes: [Quote]
    @State private var draft: String = ""
    @State private var editing: Quote?
    @State private var pendingDeleteOffsets: IndexSet?

    var body: some View {
        List {
            Section("Add quote") {
                TextField("A line that genuinely moves you", text: $draft, axis: .vertical)
                    .lineLimit(2...6)
                Button {
                    add()
                } label: {
                    Label("Add quote", systemImage: "plus")
                }
                .disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            Section {
                ForEach(quotes) { q in
                    Button { editing = q } label: {
                        Text(q.text)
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
                    Text("\(quotes.count) quotes")
                    Spacer()
                    if quotes.count < 15 {
                        Text("Aim for 15–20")
                            .foregroundStyle(.secondary)
                    }
                }
            } footer: {
                Text("Generic content becomes noise. Cut anything that doesn't actually land.")
            }
        }
        .sheet(item: $editing) { quote in
            QuoteEditorSheet(quote: quote)
        }
        .alert("Delete quote?",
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
        let nextOrder = (quotes.map(\.sortOrder).max() ?? -1) + 1
        context.insert(Quote(text: trimmed, sortOrder: nextOrder))
        try? context.save()
        draft = ""
        SnapshotRecomputer.recompute(in: context)
    }

    private func performDelete(_ offsets: IndexSet) {
        for i in offsets { context.delete(quotes[i]) }
        try? context.save()
        SnapshotRecomputer.recompute(in: context)
    }

    private func move(from source: IndexSet, to destination: Int) {
        var arr = quotes
        arr.move(fromOffsets: source, toOffset: destination)
        for (i, q) in arr.enumerated() { q.sortOrder = i }
        try? context.save()
        SnapshotRecomputer.recompute(in: context)
    }
}

private struct QuoteEditorSheet: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Bindable var quote: Quote
    @State private var text: String = ""

    var body: some View {
        NavigationStack {
            Form {
                TextField("Quote", text: $text, axis: .vertical)
                    .lineLimit(2...10)
            }
            .navigationTitle("Edit quote")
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
            .onAppear { text = quote.text }
        }
    }

    private func save() {
        quote.text = text.trimmingCharacters(in: .whitespaces)
        try? context.save()
        SnapshotRecomputer.recompute(in: context)
        dismiss()
    }
}
