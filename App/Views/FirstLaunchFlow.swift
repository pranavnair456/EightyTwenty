import SwiftUI
import SwiftData

struct FirstLaunchFlow: View {
    @Environment(\.modelContext) private var context
    @State private var step: Step = .pillars
    let onFinish: () -> Void

    enum Step: Int, CaseIterable {
        case pillars, subtasks, quotes, locations
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 0) {
                header
                Divider().padding(.vertical, 8)
                content
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                Divider()
                footer
                    .padding(.top, 8)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(Color.black.ignoresSafeArea())
            .foregroundStyle(.white)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                ForEach(Step.allCases, id: \.rawValue) { s in
                    Capsule()
                        .fill(s == step ? Color.white : Color.white.opacity(0.25))
                        .frame(height: 3)
                }
            }
            .padding(.bottom, 8)
            Text("Setup — \(stepTitle)")
                .font(.title3.weight(.semibold))
            Text(stepSubtitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
    }

    @ViewBuilder
    private var content: some View {
        switch step {
        case .pillars:   PillarsEditorContent()
        case .subtasks:  PillarsEditorContent()
        case .quotes:    QuotePoolEditorContent()
        case .locations: LocationsEditorContent()
        }
    }

    private var stepTitle: String {
        switch step {
        case .pillars:   "Processes"
        case .subtasks:  "Subtasks"
        case .quotes:    "Quote pool"
        case .locations: "Locations"
        }
    }

    private var stepSubtitle: String {
        switch step {
        case .pillars:   "Define what matters. Each process gets a category — Mental, Physical, or Social."
        case .subtasks:  "Tap a process to add 1–3 subtasks. Pick a cadence for each."
        case .quotes:    "Add 15–20 lines that genuinely move you. Avoid generic content — those become noise."
        case .locations: "Optional. Saved locations swap the Presence widget to a relevant prompt when you arrive."
        }
    }

    private var footer: some View {
        HStack {
            if step != .pillars {
                Button("Back") { step = Step(rawValue: step.rawValue - 1) ?? .pillars }
                    .buttonStyle(.bordered)
            }
            Spacer()
            if let next = Step(rawValue: step.rawValue + 1) {
                Button(continueLabel) { step = next }
                    .buttonStyle(.borderedProminent)
                    .disabled(!canContinue)
            } else {
                Button("Done") { finish() }
                    .buttonStyle(.borderedProminent)
            }
        }
    }

    private var continueLabel: String {
        (step == .quotes || step == .locations) ? "Skip" : "Continue"
    }

    private var canContinue: Bool {
        switch step {
        case .pillars:
            let pillars = (try? context.fetch(FetchDescriptor<Pillar>())) ?? []
            return !pillars.isEmpty
        case .subtasks:
            let subtasks = (try? context.fetch(FetchDescriptor<Subtask>())) ?? []
            return !subtasks.isEmpty
        case .quotes, .locations:
            return true
        }
    }

    private func finish() {
        SnapshotRecomputer.recompute(in: context)
        onFinish()
    }
}
