import Foundation
import Testing
import UIKit
@testable import Meditaring

struct WoodDetailsTests {
    var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 8) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    func sits(from start: Date, days: Int) -> [RingSource] {
        (0..<days).map { RingSource(date: start.addingTimeInterval(Double($0) * 86_400), minutes: 10, catchFractions: [0.5]) }
    }

    // MARK: Season

    @Test func summerWoodIsPaleAndWinterWoodDark() {
        #expect(Season.warmth(of: date(2025, 6, 21), southern: false, calendar: calendar) > 0.99)
        #expect(Season.warmth(of: date(2025, 12, 21), southern: false, calendar: calendar) < -0.99)
        #expect(abs(Season.warmth(of: date(2025, 3, 21), southern: false, calendar: calendar)) < 0.1)
    }

    @Test func southOfTheEquatorTheSeasonsTurnOver() {
        #expect(Season.warmth(of: date(2025, 12, 21), southern: true, calendar: calendar) > 0.99)
        #expect(Season.isSouthern(Locale(identifier: "en_AU")))
        #expect(!Season.isSouthern(Locale(identifier: "fr_CA")))
    }

    @Test func ringsCarryTheSeasonTheyGrewIn() {
        let now = date(2025, 7, 10)
        let tree = RingLayout.rings(for: [RingSource(date: date(2025, 7, 1), minutes: 5, catchFractions: []),
                                          RingSource(date: date(2025, 1, 10), minutes: 5, catchFractions: [])],
                                    now: now, calendar: calendar, southern: false)
        let january = tree.first { $0.span == .month && $0.kind == .growth }
        let july = tree.last
        #expect((january?.warmth ?? 0) < -0.8)
        #expect((july?.warmth ?? 0) > 0.9)
    }

    @Test func woodShadesLighterInSummerAndDarkerInWinter() {
        let base = (r: 0.8, g: 0.7, b: 0.5)
        let summer = Wood.shade(base, heartwood: 0, warmth: 1, seed: 48)
        let winter = Wood.shade(base, heartwood: 0, warmth: -1, seed: 48)
        let plain = Wood.shade(base, heartwood: 0, warmth: 0, seed: 48)
        #expect(summer.g > plain.g && plain.g > winter.g)
    }

    // MARK: Milestones

    @Test func knotsMarkRareSitCounts() {
        let marked = Milestones.mark(sits(from: date(2025, 1, 1), days: 120), calendar: calendar)
        let reached = marked.enumerated().filter { $0.element.milestone != nil }.map { $0.offset + 1 }
        #expect(reached == [10, 50, 100])
        #expect(marked[99].milestone == "Your 100th sit")
    }

    @Test func aPracticeCountsItsOwnSits() {
        let marked = Milestones.mark(sits(from: date(2025, 1, 1), days: 10), practice: "body scan", calendar: calendar)
        #expect(marked[9].milestone == "Your 10th sit of body scan")
    }

    @Test func theFirstSitAfterAnAnniversaryLeavesAKnot() {
        let sources = [RingSource(date: date(2024, 3, 5), minutes: 5, catchFractions: []),
                       RingSource(date: date(2025, 3, 1), minutes: 5, catchFractions: []),
                       RingSource(date: date(2025, 3, 9), minutes: 5, catchFractions: []),
                       RingSource(date: date(2025, 4, 1), minutes: 5, catchFractions: []),
                       RingSource(date: date(2027, 6, 1), minutes: 5, catchFractions: [])]
        let marked = Milestones.mark(sources, calendar: calendar).map(\.milestone)
        #expect(marked == [nil, nil, "A year since your first ring", nil, "Three years since your first ring"])
    }

    @Test func aKnotStaysOnceItsSitMergesIntoTheHeartwood() {
        let marked = Milestones.mark(sits(from: date(2025, 1, 1), days: 12), calendar: calendar)
        let tree = RingLayout.rings(for: marked, now: date(2025, 6, 1), calendar: calendar)
        let knots = tree.flatMap(\.knots)
        #expect(knots.map(\.title) == ["Your 10th sit"])
        #expect(tree.first { !$0.knots.isEmpty }?.span == .month)
        // The same place round the ring wherever it's drawn.
        let sapwood = RingLayout.rings(for: marked, now: date(2025, 1, 14), calendar: calendar)
        #expect(sapwood.flatMap(\.knots).first?.fraction == knots.first?.fraction)
    }

    // MARK: Emphasis

    @Test func emphasisWidensTheNewestRingAndKeepsTheEdge() {
        let tree = RingLayout.rings(for: sits(from: date(2025, 5, 1), days: 20), now: date(2025, 5, 21), calendar: calendar)
        let wide = TreeRingView.emphasize(tree, by: 1)
        let last = wide.last!
        #expect(abs(last.outer - tree.last!.outer) < 1e-9)
        #expect(last.width >= TreeRingView.emphasizedShare * (last.outer - RingLayout.pithRadius) - 1e-9)
        // Still stacked, edge to edge, from the pith.
        for (inner, outer) in zip(wide.dropLast(), wide.dropFirst()) {
            #expect(abs(inner.outer - outer.inner) < 1e-9)
        }
        #expect(abs(wide.first!.inner - RingLayout.pithRadius) < 1e-9)
        #expect(TreeRingView.emphasize(tree, by: 0) == tree)
    }

    // MARK: Heartwood

    @Test func ringsGoIntoTheHeartwoodOnANewDay() throws {
        let sources = sits(from: date(2025, 10, 1), days: 20)
        let merge = try #require(HeartwoodMerge(sources: sources, marksGaps: true, before: date(2025, 10, 25),
                                                now: date(2025, 10, 30), calendar: calendar))
        #expect(merge.moves.contains { $0.joins })
        let end = merge.rings(at: 1)
        let after = RingLayout.rings(for: sources, now: date(2025, 10, 30), calendar: calendar)
        let month = try #require(after.first { $0.span == .month })
        // Every ring that went in ends where its month ring is.
        for (ring, move) in zip(end, merge.moves) where move.joins {
            #expect(abs(ring.inner - month.inner) < 1e-9 && abs(ring.outer - month.outer) < 1e-9)
            #expect(ring.merging == 1)
        }
        #expect(merge.rings(at: 0).map(\.inner) == merge.moves.map(\.ring.inner))
    }

    @Test func aMonthIsNamedOnceItsLastSitHasGoneIn() throws {
        let sources = sits(from: date(2025, 9, 20), days: 5)
        let merge = try #require(HeartwoodMerge(sources: sources, marksGaps: true, before: date(2025, 10, 20),
                                                now: date(2025, 10, 30), calendar: calendar))
        #expect(merge.settledMonth == date(2025, 9, 1, hour: 0))
        #expect(merge.settledLine(now: date(2025, 10, 30), calendar: calendar) == "September has settled into the heartwood.")
    }

    @Test func noMergeWhenNothingWentIn() {
        let sources = sits(from: date(2025, 10, 20), days: 5)
        #expect(HeartwoodMerge(sources: sources, marksGaps: true, before: date(2025, 10, 25),
                               now: date(2025, 10, 26), calendar: calendar) == nil)
    }

    // MARK: Controls and sound

    @Test func lengthsReadAsANumberOverItsUnit() {
        #expect(LengthPicker.parts(10) == ("10", "min"))
        #expect(LengthPicker.parts(120) == ("2", "h"))
        #expect(LengthPicker.parts(90) == ("1:30", "h"))
    }

    @Test func theRisingToneIsAWholeWav() {
        let data = HoldFeedback.risingTone(seconds: 0.5, sampleRate: 8_000)
        #expect(data.prefix(4) == Data("RIFF".utf8))
        #expect(data.count == 44 + Int(1.4 * 8_000) * 2)
    }

    @MainActor @Test func aTreePrintsAsAPoster() throws {
        let sources = Milestones.mark(sits(from: Date.now.addingTimeInterval(-60 * 86_400), days: 50))
        let poster = TreePoster(title: "All practice", data: TreeData(sources: sources, marksGaps: true), shape: .all)
        let png = try #require(poster.png())
        let image = try #require(UIImage(data: png))
        #expect(image.size.width * image.scale == TreePoster.size.width * 2)
    }
}
