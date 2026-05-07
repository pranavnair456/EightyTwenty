import Foundation

struct CategoryCount: Codable, Hashable {
    var category: Category
    var done: Int
    var total: Int
}
