import Foundation
import Testing
@testable import Meditaring

struct RingLayoutTests {
    var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    func day(_ n: Int, hour: Int = 8) -> Date {
        Date(timeIntervalSince1970: Double(n) * 86_400 + Double(hour) * 3_600)
    }

    @Test func emptyTreeHasNoRings() {
        #expect(RingLayout.rings(for: [], calendar: calendar).isEmpty)
    }

    @Test func ringsGrowOutwardInDateOrder() {
        let rings = RingLayout.rings(for: [
            RingSource(date: day(1), minutes: 10, catchFractions: []),
            RingSource(date: day(0), minutes: 5, catchFractions: []),
        ], calendar: calendar)
        #expect(rings.map(\.kind) == [.growth, .growth])
        #expect(rings[0].inner == RingLayout.pithRadius)
        #expect(abs(rings[0].width - RingLayout.growthWidth(minutes: 5)) < 1e-9)
        #expect(rings[1].inner == rings[0].outer)
        #expect(rings[1].width > rings[0].width)
    }

    @Test func consecutiveDaysAndSameDayLeaveNoDormantLine() {
        let rings = RingLayout.rings(for: [
            RingSource(date: day(0, hour: 7), minutes: 5, catchFractions: []),
            RingSource(date: day(0, hour: 21), minutes: 5, catchFractions: []),
            RingSource(date: day(1), minutes: 5, catchFractions: []),
        ], calendar: calendar)
        #expect(rings.allSatisfy { $0.kind == .growth })
    }

    @Test func missedDaysLeaveOneThinDormantLine() {
        let rings = RingLayout.rings(for: [
            RingSource(date: day(0), minutes: 5, catchFractions: []),
            RingSource(date: day(9), minutes: 5, catchFractions: []),
        ], calendar: calendar)
        #expect(rings.map(\.kind) == [.growth, .dormant, .growth])
        #expect(abs(rings[1].width - RingLayout.dormantWidth) < 1e-9)
    }

    @Test func modeTreesSkipDormantLines() {
        let rings = RingLayout.rings(for: [
            RingSource(date: day(0), minutes: 5, catchFractions: [], mode: .cyclicSigh),
            RingSource(date: day(9), minutes: 5, catchFractions: [], mode: .cyclicSigh),
        ], marksGaps: false, calendar: calendar)
        #expect(rings.map(\.kind) == [.growth, .growth])
        #expect(rings.allSatisfy { $0.mode == .cyclicSigh })
    }

    @Test func catchMarksAreClampedToTheRing() {
        let rings = RingLayout.rings(for: [
            RingSource(date: day(0), minutes: 5, catchFractions: [-0.1, 0.5, 1.2]),
        ], calendar: calendar)
        #expect(rings[0].marks == [0, 0.5, 1])
    }

    @Test func widthIsCappedForVeryLongSits() {
        #expect(RingLayout.growthWidth(minutes: 120) == 12)
    }
}
