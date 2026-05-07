import Testing
import Foundation
@testable import EightyTwenty

struct QuoteDayTests {

    private let est: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/New_York")!
        return c
    }()

    private let pacific: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        return c
    }()

    /// Convenience: build an Eastern-time instant.
    private func est(_ y: Int, _ m: Int, _ d: Int, _ h: Int = 12, _ min: Int = 0) -> Date {
        est.date(from: DateComponents(year: y, month: m, day: d, hour: h, minute: min))!
    }

    @Test func indexStableAcrossDay() {
        // Wednesday Apr 22 2026: every hour from 06:00 EST through 04:59 EST next morning
        // should share the same dayIndex.
        let earlyMorning = est(2026, 4, 22, 6)
        let noon = est(2026, 4, 22, 12)
        let evening = est(2026, 4, 22, 23)
        let lateNight = est(2026, 4, 23, 4, 59)
        let baseline = QuoteDay.dayIndex(for: noon)
        #expect(QuoteDay.dayIndex(for: earlyMorning) == baseline)
        #expect(QuoteDay.dayIndex(for: evening) == baseline)
        #expect(QuoteDay.dayIndex(for: lateNight) == baseline)
    }

    @Test func indexIncrementsAt5AMEST() {
        // 04:59 EST and 05:00 EST on Apr 23 2026 must straddle a rollover.
        let before = est(2026, 4, 23, 4, 59)
        let after = est(2026, 4, 23, 5, 0)
        #expect(QuoteDay.dayIndex(for: after) == QuoteDay.dayIndex(for: before) + 1)
    }

    @Test func midnightLocalDoesNotTriggerRollover() {
        // The user's *local* midnight is irrelevant; only 5 AM EST matters. Midnight EST should be
        // the same logical day as the prior 11 PM EST.
        let elevenPM = est(2026, 4, 22, 23)
        let midnight = est(2026, 4, 23, 0, 0)
        #expect(QuoteDay.dayIndex(for: elevenPM) == QuoteDay.dayIndex(for: midnight))
    }

    @Test func nextResetIsNext5AMEastern() {
        // From 03:00 EST, next reset is the same day at 05:00 EST.
        let early = est(2026, 4, 22, 3)
        let next = QuoteDay.nextReset(after: early)
        #expect(next == est(2026, 4, 22, 5))
    }

    @Test func nextResetSkipsToTomorrowAfter5AM() {
        // From 06:00 EST, next reset is *tomorrow* at 05:00 EST.
        let after = est(2026, 4, 22, 6)
        let next = QuoteDay.nextReset(after: after)
        #expect(next == est(2026, 4, 23, 5))
    }

    /// DST spring-forward (2026-03-08 in US Eastern): 02:00 → 03:00 EDT. The 5 AM rollover should
    /// still produce a single increment across that day.
    @Test func springForwardHasOneRolloverThatDay() {
        let saturdayNoon = est(2026, 3, 7, 12)   // pre-DST
        let sundayNoon = est(2026, 3, 8, 12)     // post-DST (EDT)
        let mondayNoon = est(2026, 3, 9, 12)
        let satIdx = QuoteDay.dayIndex(for: saturdayNoon)
        let sunIdx = QuoteDay.dayIndex(for: sundayNoon)
        let monIdx = QuoteDay.dayIndex(for: mondayNoon)
        #expect(sunIdx == satIdx + 1)
        #expect(monIdx == sunIdx + 1)
    }

    /// DST fall-back (2026-11-01): 02:00 EDT → 01:00 EST. Same property: one increment per day.
    @Test func fallBackHasOneRolloverThatDay() {
        let saturdayNoon = est(2026, 10, 31, 12)
        let sundayNoon = est(2026, 11, 1, 12)
        let mondayNoon = est(2026, 11, 2, 12)
        let satIdx = QuoteDay.dayIndex(for: saturdayNoon)
        let sunIdx = QuoteDay.dayIndex(for: sundayNoon)
        let monIdx = QuoteDay.dayIndex(for: mondayNoon)
        #expect(sunIdx == satIdx + 1)
        #expect(monIdx == sunIdx + 1)
    }

    /// Property the user explicitly asked for: a user not in EST sees the rollover at 5 AM EST,
    /// not at 5 AM their local time. A Pacific-time user sees the rollover at 02:00 PT.
    @Test func rolloverIsAt5AMEasternRegardlessOfUserLocale() {
        // 01:59 PT on Apr 22 2026 = 04:59 EST same day → still yesterday's index.
        // 02:00 PT on Apr 22 2026 = 05:00 EST → today's index. New day from quote's perspective.
        let beforePT = pacific.date(from: DateComponents(year: 2026, month: 4, day: 22, hour: 1, minute: 59))!
        let afterPT = pacific.date(from: DateComponents(year: 2026, month: 4, day: 22, hour: 2, minute: 0))!
        #expect(QuoteDay.dayIndex(for: afterPT) == QuoteDay.dayIndex(for: beforePT) + 1)
    }
}
