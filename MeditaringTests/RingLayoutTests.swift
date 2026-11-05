import Foundation
import Testing
@testable import Meditaring

struct RingLayoutTests {
    var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    /// "Today" in these tests: Wednesday 15 June 2022, so last year is 2021.
    let now = Date(timeIntervalSince1970: 1_655_280_000)

    /// A date `daysAgo` days before `now`, at 08:00.
    func ago(_ daysAgo: Int, hour: Int = 8) -> Date {
        let today = calendar.startOfDay(for: now)
        return calendar.date(byAdding: .day, value: -daysAgo, to: today)!.addingTimeInterval(Double(hour) * 3_600)
    }

    func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 8))!
    }

    func rings(_ sources: [RingSource], marksGaps: Bool = true) -> [TreeRing] {
        RingLayout.rings(for: sources, marksGaps: marksGaps, now: now, calendar: calendar)
    }

    @Test func emptyTreeHasNoRings() {
        #expect(rings([]).isEmpty)
    }

    // MARK: Sapwood

    @Test func recentSitsGrowOutwardInDateOrder() {
        let tree = rings([
            RingSource(date: ago(1), minutes: 10, catchFractions: []),
            RingSource(date: ago(2), minutes: 5, catchFractions: []),
        ])
        #expect(tree.map(\.kind) == [.growth, .growth])
        #expect(tree.allSatisfy { $0.span == .sit })
        #expect(tree[0].inner == RingLayout.pithRadius)
        #expect(abs(tree[0].width - RingLayout.growthWidth(minutes: 5)) < 1e-9)
        #expect(tree[1].inner == tree[0].outer)
        #expect(tree[1].width > tree[0].width)
    }

    @Test func consecutiveDaysAndSameDayLeaveNoDormantLine() {
        let tree = rings([
            RingSource(date: ago(1, hour: 7), minutes: 5, catchFractions: []),
            RingSource(date: ago(1, hour: 21), minutes: 5, catchFractions: []),
            RingSource(date: ago(0), minutes: 5, catchFractions: []),
        ])
        #expect(tree.allSatisfy { $0.kind == .growth })
    }

    @Test func missedDaysLeaveOneThinDormantLine() {
        let tree = rings([
            RingSource(date: ago(20), minutes: 5, catchFractions: []),
            RingSource(date: ago(11), minutes: 5, catchFractions: []),
        ])
        #expect(tree.map(\.kind) == [.growth, .dormant, .growth])
        #expect(abs(tree[1].width - RingLayout.dormantWidth) < 1e-9)
    }

    @Test func modeTreesSkipDormantLines() {
        let tree = rings([
            RingSource(date: ago(20), minutes: 5, catchFractions: [], mode: .cyclicSigh),
            RingSource(date: ago(11), minutes: 5, catchFractions: [], mode: .cyclicSigh),
        ], marksGaps: false)
        #expect(tree.map(\.kind) == [.growth, .growth])
        #expect(tree.allSatisfy { $0.segments == [TreeRing.Segment(mode: .cyclicSigh, group: nil, fraction: 1)] })
    }

    @Test func catchMarksAreClampedToTheRing() {
        let tree = rings([RingSource(date: ago(0), minutes: 5, catchFractions: [-0.1, 0.5, 1.2])])
        #expect(tree[0].marks == [0, 0.5, 1])
        #expect(tree[0].returns == 3)
    }

    @Test func widthIsCappedForVeryLongSits() {
        #expect(RingLayout.growthWidth(minutes: 120) == 12)
    }

    // MARK: Heartwood

    @Test func sitsOlderThanFourWeeksMergeIntoMonths() {
        let tree = rings([
            RingSource(date: date(2022, 4, 3), minutes: 10, catchFractions: [0.1, 0.2]),
            RingSource(date: date(2022, 4, 20), minutes: 20, catchFractions: [0.5]),
            RingSource(date: ago(RingLayout.sapwoodDays), minutes: 5, catchFractions: []),
            RingSource(date: ago(RingLayout.sapwoodDays - 1), minutes: 5, catchFractions: []),
        ], marksGaps: false)
        // April, then May (holding the sit just outside the sapwood), then the recent sit.
        #expect(tree.map(\.span) == [.month, .month, .sit])
        #expect(tree[0].returns == 3)
        #expect(tree[0].marks.isEmpty)
        #expect(tree[0].isHeartwood && !tree[2].isHeartwood)
    }

    @Test func monthsBeforeLastYearMergeIntoYears() {
        let tree = rings([
            RingSource(date: date(2019, 3, 1), minutes: 10, catchFractions: []),
            RingSource(date: date(2019, 9, 1), minutes: 10, catchFractions: []),
            RingSource(date: date(2020, 6, 1), minutes: 10, catchFractions: []),
            RingSource(date: date(2021, 1, 10), minutes: 10, catchFractions: []),
            RingSource(date: date(2021, 1, 20), minutes: 10, catchFractions: []),
        ], marksGaps: false)
        #expect(tree.map(\.span) == [.year, .year, .month])
        #expect(abs(tree[0].width - RingLayout.mergedWidth(minutes: 20)) < 1e-9)
    }

    @Test func emptyMonthsAndYearsShowAsBreaksOnTheGlobalTreeOnly() {
        let sources = [
            RingSource(date: date(2018, 5, 1), minutes: 10, catchFractions: []),
            RingSource(date: date(2020, 5, 1), minutes: 10, catchFractions: []),
            RingSource(date: date(2021, 1, 5), minutes: 10, catchFractions: []),
            RingSource(date: date(2021, 3, 5), minutes: 10, catchFractions: []),
        ]
        let global = rings(sources)
        // 2018, empty 2019, 2020, Jan 2021, empty Feb, Mar, then every empty month up to the sapwood.
        #expect(Array(global.prefix(6).map(\.kind)) == [.growth, .dormant, .growth, .growth, .dormant, .growth])
        #expect(global.dropFirst(6).allSatisfy { $0.kind == .dormant })
        #expect(rings(sources, marksGaps: false).allSatisfy { $0.kind == .growth })
    }

    @Test func mixedMonthsSplitIntoSegmentsByMinutes() {
        let tree = rings([
            RingSource(date: date(2022, 3, 1), minutes: 30, catchFractions: [], mode: .natural, group: "natural"),
            RingSource(date: date(2022, 3, 2), minutes: 10, catchFractions: [], mode: .box, group: "box"),
            RingSource(date: date(2022, 3, 3), minutes: 30, catchFractions: [], mode: .natural, group: "natural"),
            RingSource(date: date(2022, 3, 4), minutes: 30, catchFractions: [], mode: .box, group: "box"),
        ], marksGaps: false)
        #expect(tree[0].segments.map(\.group) == ["natural", "box"])
        #expect(tree[0].segments.map(\.fraction) == [0.6, 0.4])
    }

    @Test func heartwoodNeverCrowdsOutTheSapwood() {
        // Four years of daily hour-long sits, then a single short recent one.
        let old = (0..<1_400).map { RingSource(date: ago(40 + $0), minutes: 60, catchFractions: []) }
        let tree = rings(old + [RingSource(date: ago(1), minutes: 5, catchFractions: [])], marksGaps: false)
        let heartwood = tree.filter(\.isHeartwood).reduce(0) { $0 + $1.width }
        let sapwood = tree.filter { !$0.isHeartwood }.reduce(0) { $0 + $1.width }
        #expect(abs(heartwood - RingLayout.maxHeartwoodRatio * sapwood) < 1e-9)
        #expect(tree.count < 40)
    }

    @Test func ringsStackWithoutGapsOrOverlaps() {
        let sources = (0..<900).map { RingSource(date: ago($0 * 2), minutes: 10, catchFractions: []) }
        let tree = rings(sources)
        #expect(tree.first?.inner == RingLayout.pithRadius)
        for (outer, inner) in zip(tree.dropFirst(), tree) {
            #expect(abs(outer.inner - inner.outer) < 1e-9)
        }
    }

    // MARK: Stats

    @Test func statsAddUpPerGroupInTheOrderFirstSat() {
        let sources = [
            RingSource(date: ago(3), minutes: 10, catchFractions: [0.5], group: "box"),
            RingSource(date: ago(5), minutes: 5, catchFractions: [0.2, 0.4], group: "natural"),
            RingSource(date: ago(4), minutes: 3, catchFractions: [], group: "box"),
            RingSource(date: ago(2), minutes: 7, catchFractions: [0.1]),
        ]
        #expect(RingStats.byGroup(sources) == [
            RingStats(group: "natural", sits: 1, minutes: 5, returns: 2),
            RingStats(group: "box", sits: 2, minutes: 13, returns: 1),
        ])
        #expect(RingStats.total(of: sources) == RingStats(sits: 4, minutes: 25, returns: 4))
    }
}

struct FormatTests {
    @Test func groupsThousandsWithCommas() {
        #expect(Format.number(999) == "999")
        #expect(Format.number(1_757) == "1,757")
        #expect(Format.number(1_234_567) == "1,234,567")
        #expect(Format.count(1, "sit") == "1 sit")
        #expect(Format.count(3_906, "return") == "3,906 returns")
    }

    @Test func spellsOutPracticeTimeFromTheLargestUnit() {
        #expect(Format.practiceTime(minutes: 0.2) == "under a minute")
        #expect(Format.practiceTime(minutes: 1) == "1 minute")
        #expect(Format.practiceTime(minutes: 1_000) == "16 hours, 40 minutes")
        #expect(Format.practiceTime(minutes: 1_440 * 8) == "1 week, 1 day")
        // 4 months of 43,800 min, then 24,800 min: 2 weeks, 3 days, 5 hours, 20 minutes.
        #expect(Format.practiceTime(minutes: 200_000) == "4 months, 2 weeks, 3 days, 5 hours, 20 minutes")
        #expect(Format.practiceTime(minutes: 525_600) == "1 year")
        #expect(Format.practiceTime(minutes: 525_600 * 2 + 43_800 + 61) == "2 years, 1 month, 1 hour, 1 minute")
    }
}
