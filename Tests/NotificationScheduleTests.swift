import Testing
import Foundation
import UserNotifications
@testable import EightyTwenty

struct NotificationScheduleTests {

    @Test func emptyWeekdaySetRoundTrips() {
        let raw = NotificationSchedule.encode([])
        #expect(raw == 0)
        #expect(NotificationSchedule.decode(raw) == [])
    }

    @Test func singleWeekdayRoundTrips() {
        let raw = NotificationSchedule.encode([.wed])
        #expect(NotificationSchedule.decode(raw) == [.wed])
    }

    @Test func allWeekdaysRoundTrip() {
        let all: Set<Weekday> = Set(Weekday.allCases)
        let raw = NotificationSchedule.encode(all)
        #expect(NotificationSchedule.decode(raw) == all)
    }

    @Test func interiorSubsetRoundTrips() {
        let subset: Set<Weekday> = [.mon, .wed, .fri]
        let raw = NotificationSchedule.encode(subset)
        #expect(NotificationSchedule.decode(raw) == subset)
    }

    @Test func computedAccessorRoundTrips() {
        let s = NotificationSchedule(hour: 14, minute: 30, weekdays: [.tue, .thu], body: "test")
        #expect(s.weekdays == [.tue, .thu])
        s.weekdays = [.sat, .sun]
        #expect(s.weekdays == [.sat, .sun])
    }

    @Test func makeRequestEncodesWeekdayAndTime() {
        let s = NotificationSchedule(hour: 14, minute: 30, weekdays: [.mon, .wed, .fri], body: "test")
        let request = NotificationScheduler.makeRequest(for: s, weekday: .wed)
        let trigger = request.trigger as? UNCalendarNotificationTrigger
        #expect(trigger != nil)
        #expect(trigger?.dateComponents.hour == 14)
        #expect(trigger?.dateComponents.minute == 30)
        #expect(trigger?.dateComponents.weekday == Weekday.wed.rawValue)
        #expect(trigger?.repeats == true)
    }

    @Test func notificationContentIsSilent() {
        let s = NotificationSchedule(hour: 9, minute: 0, weekdays: [.mon], body: "Random conversation now.")
        let request = NotificationScheduler.makeRequest(for: s, weekday: .mon)
        // Spec invariant: silent banners only — no sound, no badge.
        #expect(request.content.sound == nil)
        #expect(request.content.badge == nil)
        #expect(request.content.body == "Random conversation now.")
    }

    @Test func makeRequestWithNilPillarUsesAppName() {
        let s = NotificationSchedule(hour: 9, minute: 0, weekdays: [.mon], body: "x", pillar: nil)
        let request = NotificationScheduler.makeRequest(for: s, weekday: .mon)
        #expect(request.content.title == "EightyTwenty")
    }

    @Test func identifierFormatStable() {
        let id = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
        let identifier = NotificationScheduler.identifier(scheduleID: id, weekday: .fri)
        #expect(identifier == "et-schedule-00000000-0000-0000-0000-000000000001-6")
        #expect(identifier.hasPrefix(NotificationScheduler.identifierPrefix))
    }
}
