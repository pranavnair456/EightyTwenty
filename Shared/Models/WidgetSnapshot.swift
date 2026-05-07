import Foundation
import SwiftData

@Model
final class WidgetSnapshot {
    @Attribute(.unique) var id: UUID

    var dailyQuote: String
    var presencePrompt: String
    var presenceLocationName: String?

    var dailyDoneCount: Int
    var dailyTotalCount: Int
    private var dailyByCategoryData: Data
    var weeklyDoneCount: Int
    var weeklyTotalCount: Int
    private var pendingWeeklyPillarNamesData: Data
    var updatedAt: Date

    static let singletonID = UUID(uuidString: "00000000-0000-0000-0000-00000000FACE")!

    init(id: UUID = singletonID,
         dailyQuote: String = "",
         presencePrompt: String = "",
         presenceLocationName: String? = nil,
         dailyDoneCount: Int = 0,
         dailyTotalCount: Int = 0,
         dailyByCategory: [CategoryCount] = [],
         weeklyDoneCount: Int = 0,
         weeklyTotalCount: Int = 0,
         pendingWeeklyPillarNames: [String] = [],
         updatedAt: Date = .now) {
        self.id = id
        self.dailyQuote = dailyQuote
        self.presencePrompt = presencePrompt
        self.presenceLocationName = presenceLocationName
        self.dailyDoneCount = dailyDoneCount
        self.dailyTotalCount = dailyTotalCount
        self.dailyByCategoryData = (try? JSONEncoder().encode(dailyByCategory)) ?? Data()
        self.weeklyDoneCount = weeklyDoneCount
        self.weeklyTotalCount = weeklyTotalCount
        self.pendingWeeklyPillarNamesData = (try? JSONEncoder().encode(pendingWeeklyPillarNames)) ?? Data()
        self.updatedAt = updatedAt
    }

    var dailyByCategory: [CategoryCount] {
        get { (try? JSONDecoder().decode([CategoryCount].self, from: dailyByCategoryData)) ?? [] }
        set { dailyByCategoryData = (try? JSONEncoder().encode(newValue)) ?? Data() }
    }

    var pendingWeeklyPillarNames: [String] {
        get { (try? JSONDecoder().decode([String].self, from: pendingWeeklyPillarNamesData)) ?? [] }
        set { pendingWeeklyPillarNamesData = (try? JSONEncoder().encode(newValue)) ?? Data() }
    }
}
