import Foundation

enum Category: String, Codable, CaseIterable, Hashable, Identifiable {
    case mental
    case physical
    case social

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .mental:   "Mental"
        case .physical: "Physical"
        case .social:   "Social"
        }
    }

    var shortLetter: String {
        switch self {
        case .mental:   "M"
        case .physical: "P"
        case .social:   "S"
        }
    }
}
