import Foundation
import SwiftData

@Model
final class Completion {
    @Attribute(.unique) var id: UUID
    var subtask: Subtask?
    var periodKey: String
    var completedAt: Date

    init(id: UUID = UUID(),
         subtask: Subtask? = nil,
         periodKey: String,
         completedAt: Date = .now) {
        self.id = id
        self.subtask = subtask
        self.periodKey = periodKey
        self.completedAt = completedAt
    }
}
