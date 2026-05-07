import AppIntents
import Foundation

struct OpenCompletionIntent: AppIntent {
    static let title: LocalizedStringResource = "Open EightyTwenty"
    static let description = IntentDescription("Opens EightyTwenty to today's completion list.")
    static let openAppWhenRun: Bool = true

    func perform() async throws -> some IntentResult {
        await MainActor.run {
            NotificationCenter.default.post(name: .openEightyTwentyCompletion, object: nil)
        }
        return .result()
    }
}
