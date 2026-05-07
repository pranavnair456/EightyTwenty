import Foundation
import SwiftData

@Model
final class Pillar {
    @Attribute(.unique) var id: UUID
    var name: String
    var sortOrder: Int

    /// Category attached to the process itself. Optional because existing rows from before this attribute existed
    /// migrate as nil — the user assigns one via the editor. Nil pillars sort under an "Uncategorized" section.
    private var categoryRaw: String?

    @Relationship(deleteRule: .cascade, inverse: \Subtask.pillar)
    var subtasks: [Subtask] = []

    init(id: UUID = UUID(), name: String, sortOrder: Int, category: Category? = nil) {
        self.id = id
        self.name = name
        self.sortOrder = sortOrder
        self.categoryRaw = category?.rawValue
    }

    var category: Category? {
        get {
            guard let raw = categoryRaw else { return nil }
            return Category(rawValue: raw)
        }
        set { categoryRaw = newValue?.rawValue }
    }
}
