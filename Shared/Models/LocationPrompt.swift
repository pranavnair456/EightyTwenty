import Foundation
import SwiftData

@Model
final class LocationPrompt {
    @Attribute(.unique) var id: UUID
    var text: String
    var location: SavedLocation?
    var sortOrder: Int

    init(id: UUID = UUID(),
         text: String,
         location: SavedLocation? = nil,
         sortOrder: Int = 0) {
        self.id = id
        self.text = text
        self.location = location
        self.sortOrder = sortOrder
    }
}
