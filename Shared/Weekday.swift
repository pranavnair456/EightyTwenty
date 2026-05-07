import Foundation

enum Weekday: Int, Codable, CaseIterable, Hashable, Identifiable {
    case sun = 1, mon, tue, wed, thu, fri, sat

    var id: Int { rawValue }

    var shortLabel: String {
        switch self {
        case .sun: "S"
        case .mon: "M"
        case .tue: "T"
        case .wed: "W"
        case .thu: "T"
        case .fri: "F"
        case .sat: "S"
        }
    }

    var threeLetter: String {
        switch self {
        case .sun: "Sun"
        case .mon: "Mon"
        case .tue: "Tue"
        case .wed: "Wed"
        case .thu: "Thu"
        case .fri: "Fri"
        case .sat: "Sat"
        }
    }

    static func from(date: Date, calendar: Calendar = .current) -> Weekday {
        let n = calendar.component(.weekday, from: date)
        return Weekday(rawValue: n) ?? .sun
    }
}
