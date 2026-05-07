import Foundation
import SwiftData

@Model
final class SavedLocation {
    @Attribute(.unique) var id: UUID
    var name: String
    var latitude: Double
    var longitude: Double
    var radiusMeters: Double

    @Relationship(deleteRule: .cascade, inverse: \LocationPrompt.location)
    var prompts: [LocationPrompt] = []

    init(id: UUID = UUID(),
         name: String,
         latitude: Double,
         longitude: Double,
         radiusMeters: Double = 100) {
        self.id = id
        self.name = name
        self.latitude = latitude
        self.longitude = longitude
        self.radiusMeters = radiusMeters
    }
}
