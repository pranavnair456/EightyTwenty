import SwiftUI
import SwiftData

struct SubtaskEditor: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Pillar.sortOrder) private var pillars: [Pillar]

    let existing: Subtask?
    let defaultPillar: Pillar?

    @State private var name: String = ""
    @State private var pillarSelection: PillarChoice = .adhoc
    @State private var cadenceKind: CadenceKind = .daily
    @State private var selectedDays: Set<Weekday> = []

    enum CadenceKind: String, CaseIterable, Identifiable {
        case daily, specificDays, weekly
        var id: String { rawValue }
        var label: String {
            switch self {
            case .daily: "Daily"
            case .specificDays: "Specific days"
            case .weekly: "Weekly"
            }
        }
    }

    /// We can't use an optional Pillar in a Picker tag cleanly, so wrap in a typed choice.
    enum PillarChoice: Hashable {
        case adhoc
        case pillar(UUID)
    }

    init(existing: Subtask?, defaultPillar: Pillar? = nil) {
        self.existing = existing
        self.defaultPillar = defaultPillar
    }

    var body: some View {
        Form {
            Section("Name") {
                TextField("e.g. Write one line of code", text: $name)
                VStack(alignment: .leading, spacing: 6) {
                    Text("1. Is it fully in your control? If it depends on someone else's response or your body's cooperation, rewrite as the upstream action.")
                    Text("2. Can you answer yes/no honestly at the end of the day? If the wording is fuzzy, tighten it.")
                    Text("3. If you only did this, would the Pillar move? If not, there's probably a higher-leverage Process you're missing.")
                }
                .font(.footnote.italic())
                .foregroundStyle(.secondary)
            }
            Section("Pillar") {
                Picker("Pillar", selection: $pillarSelection) {
                    Text("Ad-hoc").tag(PillarChoice.adhoc)
                    ForEach(pillars) { p in
                        Text(p.name).tag(PillarChoice.pillar(p.id))
                    }
                }
            }
            Section("Cadence") {
                Picker("Cadence", selection: $cadenceKind) {
                    ForEach(CadenceKind.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)

                if cadenceKind == .specificDays {
                    HStack(spacing: 6) {
                        ForEach(Weekday.allCases) { wd in
                            Button {
                                if selectedDays.contains(wd) { selectedDays.remove(wd) }
                                else { selectedDays.insert(wd) }
                            } label: {
                                Text(wd.shortLabel)
                                    .font(.caption.weight(.semibold))
                                    .frame(width: 32, height: 32)
                                    .background(
                                        Circle().fill(selectedDays.contains(wd) ? Color.white : Color.clear)
                                    )
                                    .overlay(Circle().stroke(Color.white.opacity(0.4), lineWidth: 1))
                                    .foregroundStyle(selectedDays.contains(wd) ? .black : .white)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
        .navigationTitle(existing == nil ? "New Process" : "Edit Process")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button("Save") { save() }
                    .disabled(!isValid)
            }
            ToolbarItem(placement: .topBarLeading) {
                Button("Cancel") { dismiss() }
            }
        }
        .onAppear(perform: load)
    }

    private var isValid: Bool {
        guard !name.trimmingCharacters(in: .whitespaces).isEmpty else { return false }
        if cadenceKind == .specificDays && selectedDays.isEmpty { return false }
        return true
    }

    private func load() {
        if let s = existing {
            name = s.name
            pillarSelection = s.pillar.map { .pillar($0.id) } ?? .adhoc
            switch s.cadence {
            case .daily:
                cadenceKind = .daily
            case .specificDays(let days):
                cadenceKind = .specificDays
                selectedDays = days
            case .weekly:
                cadenceKind = .weekly
            }
        } else if let dp = defaultPillar {
            pillarSelection = .pillar(dp.id)
        }
    }

    private func save() {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        let chosenPillar: Pillar? = {
            switch pillarSelection {
            case .adhoc: return nil
            case .pillar(let id): return pillars.first { $0.id == id }
            }
        }()
        let cadence: Cadence = {
            switch cadenceKind {
            case .daily:        return .daily
            case .specificDays: return .specificDays(selectedDays)
            case .weekly:       return .weekly
            }
        }()

        if let s = existing {
            s.name = trimmed
            s.pillar = chosenPillar
            s.cadence = cadence
        } else {
            let nextOrder = (chosenPillar?.subtasks.map(\.sortOrder).max() ?? -1) + 1
            // Subtask's category field still exists in the schema for migration safety; default to mental for
            // new subtasks. Per-category breakdown now derives from pillar.category, not subtask.category.
            let s = Subtask(name: trimmed, category: .mental, cadence: cadence, pillar: chosenPillar, sortOrder: nextOrder)
            context.insert(s)
        }
        try? context.save()
        SnapshotRecomputer.recompute(in: context)
        dismiss()
    }
}
