import Foundation
import SwiftUI
import Testing
@testable import Meditaring

struct RingSelectionTests {
    var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    /// Wednesday 15 June 2022, as in the layout tests.
    let now = Date(timeIntervalSince1970: 1_655_280_000)

    func ago(_ days: Int, hour: Int = 8) -> Date {
        calendar.date(byAdding: .day, value: -days, to: calendar.startOfDay(for: now))!
            .addingTimeInterval(Double(hour) * 3_600)
    }

    func rings(_ sources: [RingSource], marksGaps: Bool = true) -> [TreeRing] {
        RingLayout.rings(for: sources, marksGaps: marksGaps, now: now, calendar: calendar)
    }

    /// Three sits the day before yesterday, a break, then one this morning.
    var busyTree: [TreeRing] {
        rings([
            RingSource(date: ago(4, hour: 7), minutes: 10, catchFractions: [0.5]),
            RingSource(date: ago(4, hour: 12), minutes: 5, catchFractions: [], note: "rain"),
            RingSource(date: ago(4, hour: 21), minutes: 20, catchFractions: [0.1, 0.9]),
            RingSource(date: ago(0), minutes: 10, catchFractions: []),
        ])
    }

    // MARK: Adaptive sapwood

    @Test func sapwoodKeepsFourWeeksWhenUncrowded() {
        let dates = (0..<28).map { ago($0) }.reversed()
        #expect(RingLayout.sapwoodStart(for: Array(dates), now: now, calendar: calendar) == calendar.startOfDay(for: ago(27)))
    }

    @Test func crowdedSapwoodGivesItsOldestDaysToTheHeartwood() {
        // Three sits a day for four weeks: 84 sits, more than the sapwood keeps.
        let dates = (0..<28).reversed().flatMap { day in [7, 12, 20].map { ago(day, hour: $0) } }
        let start = RingLayout.sapwoodStart(for: dates, now: now, calendar: calendar)
        let held = dates.filter { $0 >= start }.count
        #expect(held <= RingLayout.maxSapwoodSits)
        #expect(held > RingLayout.maxSapwoodSits - 3, "it gives up whole days, no more than it must")
        #expect(start == calendar.startOfDay(for: start))
        let tree = rings(dates.map { RingSource(date: $0, minutes: 10, catchFractions: []) })
        #expect(tree.filter { $0.span == .sit }.count == held)
    }

    @Test func sapwoodAlwaysKeepsAWeek() {
        let dates = (0..<10).reversed().flatMap { day in (0..<10).map { ago(day, hour: $0 + 6) } }
        let start = RingLayout.sapwoodStart(for: dates, now: now, calendar: calendar)
        #expect(start == calendar.startOfDay(for: ago(RingLayout.minSapwoodDays - 1)))
    }

    // MARK: Picks

    @Test func homePicksGroupADaysSits() {
        let tree = busyTree
        // Three sits, the break, then today's sit.
        #expect(tree.map(\.kind) == [.growth, .growth, .growth, .dormant, .growth])
        #expect(RingSelection.picks(in: tree, byDay: true, calendar: calendar) == [0...2, 3...3, 4...4])
        #expect(RingSelection.pick(holding: 1, in: tree, byDay: true, calendar: calendar) == 0...2)
    }

    @Test func exploringPicksEveryRingAlone() {
        #expect(RingSelection.picks(in: busyTree, byDay: false, calendar: calendar).map(\.count) == [1, 1, 1, 1, 1])
    }

    @Test func monthsAreNeverGroupedWithSits() {
        let tree = rings([
            RingSource(date: ago(60), minutes: 10, catchFractions: []),
            RingSource(date: ago(1), minutes: 10, catchFractions: []),
        ], marksGaps: false)
        #expect(RingSelection.picks(in: tree, byDay: true, calendar: calendar) == [0...0, 1...1])
    }

    @Test func steppingMovesADayAtATimeAndStopsAtTheEnds() {
        let tree = busyTree
        let step = { (from: ClosedRange<Int>?, by: Int) in
            RingSelection.step(from: from, by: by, in: tree, byDay: true, calendar: calendar)
        }
        #expect(step(nil, -1) == 4...4, "with nothing picked, it starts from the newest")
        #expect(step(4...4, -1) == 3...3)
        #expect(step(3...3, -1) == 0...2)
        #expect(step(0...2, -1) == 0...2)
        #expect(step(0...2, 1) == 3...3)
        #expect(step(4...4, 1) == 4...4)
    }

    @Test func emptyTreeHasNothingToStepTo() {
        #expect(RingSelection.step(from: nil, by: 1, in: [], byDay: true) == nil)
    }

    // MARK: Hitting thin rings

    @Test func aTapInsideARingTakesIt() {
        let tree = busyTree
        #expect(RingSelection.ring(atRadius: (tree[2].inner + tree[2].outer) / 2, in: tree, tolerance: 0) == 2)
    }

    @Test func aNearMissTakesTheNearestRingWithinTolerance() {
        let tree = busyTree
        let outside = tree.last!.outer + 1
        #expect(RingSelection.ring(atRadius: outside, in: tree, tolerance: 2) == tree.count - 1)
        #expect(RingSelection.ring(atRadius: outside, in: tree, tolerance: 0.5) == nil)
    }

    @Test func thePithLetsGo() {
        #expect(RingSelection.ring(atRadius: RingLayout.pithRadius / 2, in: busyTree, tolerance: 10) == nil)
    }

    @Test func screenTapsFindRingsThroughTheZoom() {
        let tree = busyTree
        let size = CGSize(width: 300, height: 300)
        let viewport = TreeViewport(zoom: 3, offset: CGSize(width: 20, height: -10))
        let point = TreeRingView.point(onRing: 2, fraction: 0.25, in: size, rings: tree, shape: .all, viewport: viewport)!
        #expect(TreeRingView.ring(at: point, in: size, rings: tree, shape: .all, viewport: viewport) == 2)
        #expect(abs(TreeRingView.fraction(at: point, in: size, viewport: viewport) - 0.25) < 0.01)
    }

    // MARK: Describing a pick

    @Test func aDayOfSitsIsSummedUp() {
        let text = RingSelection.describe(0...2, in: busyTree, calendar: calendar)
        #expect(text.components(separatedBy: "\n")[0].hasSuffix(" · 3 sits · 35 minutes · 3 returns"))
        #expect(text.contains("\u{201C}rain\u{201D}"))
    }

    @Test func aSingleRingDescribesItself() {
        let tree = busyTree
        #expect(RingSelection.describe(4...4, in: tree, calendar: calendar) == tree[4].describe(calendar: calendar))
    }

    // MARK: Viewport

    @Test func zoomingKeepsThePointUnderTheFingers() {
        let size = CGSize(width: 300, height: 300)
        let anchor = CGPoint(x: 200, y: 120)
        let zoomed = TreeViewport().zoomed(to: 4, about: anchor, in: size)
        let back = zoomed.toScreen(TreeViewport().toTree(anchor, in: size), in: size)
        #expect(abs(back.x - anchor.x) < 1e-9 && abs(back.y - anchor.y) < 1e-9)
    }

    @Test func viewportStaysWithinBounds() {
        let size = CGSize(width: 300, height: 300)
        #expect(TreeViewport().zoomed(to: 0.2, about: .zero, in: size) == TreeViewport())
        #expect(TreeViewport().zoomed(to: 100, about: .zero, in: size).zoom == TreeViewport.maxZoom)
        // As far as its whole growth (300), short of its bark reaching the middle (0.95 × 300).
        let moved = TreeViewport(zoom: 2).moved(by: CGSize(width: 1_000, height: -1_000), in: size)
        #expect(moved.offset == CGSize(width: 285, height: -285))
        // Barely zoomed, it moves only twice its little growth.
        let nudged = TreeViewport(zoom: 1.1).moved(by: CGSize(width: 1_000, height: 0), in: size)
        #expect(abs(nudged.offset.width - 30) < 1e-9)
    }

    @Test func aTallFrameGrowsFromItsShorterSide() {
        // A full screen held upright: the slice is fitted to the width, so it moves as it would in a square.
        let tall = TreeViewport(zoom: 2).moved(by: CGSize(width: 0, height: 1_000), in: CGSize(width: 300, height: 650))
        let square = TreeViewport(zoom: 2).moved(by: CGSize(width: 0, height: 1_000), in: CGSize(width: 300, height: 300))
        #expect(tall.offset == square.offset)
    }
}

struct RingFactsTests {
    var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    let now = Date(timeIntervalSince1970: 1_655_280_000)

    @Test func aSitRingTellsWhatItsSitHeld() {
        let start = now.addingTimeInterval(-3_600)
        let ring = RingLayout.rings(for: [RingSource(date: start, minutes: 12, catchFractions: [0.2, 0.4, 0.6], mode: .box)],
                                    now: now, calendar: calendar)[0]
        let sit = SitSnapshot(startedAt: start, plannedSeconds: 600, sitSeconds: 720, catchOffsets: [1, 2, 3],
                              completed: true, mode: .box, timing: BoxTiming().rawValue, extraSeconds: 120,
                              moodBefore: -1, moodAfter: 2)
        let facts = RingFacts(ring: ring, sit: sit, label: { $0 }, calendar: calendar)
        let byName = Dictionary(uniqueKeysWithValues: facts.facts.map { ($0.name, $0.value) })
        #expect(facts.title.contains("2022"))
        #expect(byName["Practice"] == SessionMode.box.title)
        #expect(byName["Sat"] == "12 minutes")
        #expect(byName["Planned"] == "10 minutes")
        #expect(byName["After the bell"] == "2 minutes")
        #expect(byName["Returns"] == "3")
        #expect(byName["Felt before"] == "Slightly unpleasant")
        #expect(byName["Felt after"] == "Pleasant")
    }

    @Test func aMonthShowsHowItsTimeWasShared() {
        let day = { (d: Int) in self.calendar.date(from: DateComponents(year: 2022, month: 3, day: d, hour: 8))! }
        let ring = RingLayout.rings(for: [
            RingSource(date: day(2), minutes: 30, catchFractions: [], mode: .box, group: "box"),
            RingSource(date: day(9), minutes: 10, catchFractions: [], mode: .natural, group: "natural"),
        ], marksGaps: false, now: now, calendar: calendar)[0]
        let facts = RingFacts(ring: ring, sit: nil, label: { $0.uppercased() }, calendar: calendar)
        #expect(facts.title.contains("2022"))
        let names = facts.facts.map(\.name)
        #expect(names.prefix(4) == ["Sits", "Practice", "Returns", "Average sit"])
        #expect(Array(names.suffix(2)) == ["BOX", "NATURAL"], "largest share first")
        #expect(facts.facts.last?.value == "10 minutes · 25%")
    }
}
