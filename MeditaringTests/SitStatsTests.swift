import Foundation
import Testing
@testable import Meditaring

struct SitStatsTests {
    var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    /// "Today": Wednesday 15 June 2022, 12:00 UTC.
    let now = Date(timeIntervalSince1970: 1_655_294_400)

    func ago(_ daysAgo: Int, hour: Int = 8) -> Date {
        let today = calendar.startOfDay(for: now)
        return calendar.date(byAdding: .day, value: -daysAgo, to: today)!.addingTimeInterval(Double(hour) * 3_600)
    }

    func sit(_ daysAgo: Int, minutes: Double = 10, returns: Int = 2, mode: SessionMode = .natural,
             hour: Int = 8, completed: Bool = true) -> SitRecord {
        SitRecord(date: ago(daysAgo, hour: hour), seconds: minutes * 60, returns: returns, mode: mode,
                  completed: completed)
    }

    func stats(_ records: [SitRecord], _ period: StatsPeriod = .all, mode: SessionMode? = nil) -> SitStats {
        SitStats(records: records, period: period, mode: mode, now: now, calendar: calendar)
    }

    @Test func emptyHistoryHasNoNumbers() {
        let s = stats([])
        #expect(s.sits == 0)
        #expect(s.buckets.isEmpty)
        #expect(s.averageMinutes == 0)
        #expect(s.currentStreak == 0)
    }

    @Test func totalsTheSitsOfThePeriod() {
        let s = stats([sit(0, minutes: 10, returns: 3), sit(3, minutes: 20, returns: 1, completed: false),
                       sit(10, minutes: 30)], .week)
        #expect(s.sits == 2)
        #expect(s.minutes == 30)
        #expect(s.returns == 4)
        #expect(s.averageMinutes == 15)
        #expect(s.longestSeconds == 1_200)
        #expect(s.completedShare == 0.5)
        #expect(s.returnsPerTenMinutes == 4.0 / 3)
        #expect(s.daysSat == 2)
        #expect(s.daysInPeriod == 7)
    }

    @Test func aPeriodCoversWholeDaysIncludingToday() {
        // Six days ago at midnight is in the 7 days; seven days ago is not.
        let s = stats([sit(6, hour: 0), sit(7, hour: 23)], .week)
        #expect(s.sits == 1)
    }

    @Test func leavesOutSitsTooShortForARing() {
        let s = stats([sit(0, minutes: 0.2), sit(1)])
        #expect(s.sits == 1)
    }

    @Test func filtersByPractice() {
        let records = [sit(0, mode: .box), sit(1, mode: .natural), sit(2, mode: .box)]
        let box = stats(records, mode: .box)
        #expect(box.sits == 2)
        #expect(box.byMode.map(\.mode) == [.box])
        let all = stats(records)
        #expect(all.byMode.map(\.mode) == [.box, .natural])
        #expect(all.byMode.map(\.sits) == [2, 1])
    }

    @Test func aStreakSurvivesUntilAWholeDayIsMissed() {
        #expect(stats([sit(0), sit(1), sit(2), sit(4)]).currentStreak == 3)
        #expect(stats([sit(1), sit(2)]).currentStreak == 2)
        #expect(stats([sit(2), sit(3)]).currentStreak == 0)
    }

    @Test func theCurrentStreakIgnoresThePeriod() {
        let records = (0..<10).map { sit($0) }
        let s = stats(records, .week)
        #expect(s.currentStreak == 10)
        #expect(s.longestStreak == 7)
    }

    @Test func findsTheLongestStreak() {
        let records = [sit(0), sit(5), sit(6), sit(7), sit(8), sit(20), sit(21)]
        #expect(stats(records).longestStreak == 4)
    }

    @Test func twoSitsOnADayCountAsOneDay() {
        let s = stats([sit(0, hour: 7), sit(0, hour: 19)])
        #expect(s.daysSat == 1)
        #expect(s.currentStreak == 1)
    }

    @Test func groupsSitsByTimeOfDay() {
        let s = stats([sit(0, hour: 6), sit(1, hour: 13), sit(2, hour: 18), sit(3, hour: 23), sit(4, hour: 2)])
        #expect(s.byDayPart == [.morning: 1, .afternoon: 1, .evening: 1, .night: 2])
    }

    @Test func chartsEveryDayOfTheWeekEvenWithoutASit() {
        let s = stats([sit(0, minutes: 5, mode: .box), sit(0, minutes: 10, hour: 18), sit(2, minutes: 15)], .week)
        #expect(s.bucketSize == .day)
        #expect(s.buckets.count == 7)
        #expect(s.buckets.last?.minutes == [.box: 5, .natural: 10])
        #expect(s.buckets[4].total == 15)
        #expect(s.buckets[5].total == 0)
    }

    @Test func aYearChartsMonths() {
        let s = stats([sit(0), sit(300)], .year)
        #expect(s.bucketSize == .month)
        #expect(s.buckets.count == 13) // June 2021 to June 2022
        #expect(s.buckets.map(\.total).reduce(0, +) == 20)
    }

    @Test func allTimeBarsGrowWithTheHistory() {
        #expect(SitStats.bucketSize(for: .all, days: 20) == .day)
        #expect(SitStats.bucketSize(for: .all, days: 100) == .week)
        #expect(SitStats.bucketSize(for: .all, days: 700) == .month)
        #expect(SitStats.bucketSize(for: .all, days: 2_000) == .year)
        let s = stats([sit(0), sit(9)])
        #expect(s.daysInPeriod == 10)
        #expect(s.buckets.count == 10)
    }
}
