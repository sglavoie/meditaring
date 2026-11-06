import Foundation
import Testing
@testable import Meditaring

struct TreeDetailTests {
    var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    /// Wednesday 15 June 2022, as in the layout tests.
    let now = Date(timeIntervalSince1970: 1_655_280_000)

    func ago(_ days: Int) -> Date {
        calendar.date(byAdding: .day, value: -days, to: calendar.startOfDay(for: now))!.addingTimeInterval(8 * 3_600)
    }

    func rings(_ sources: [RingSource]) -> [TreeRing] {
        RingLayout.rings(for: sources, now: now, calendar: calendar)
    }

    // MARK: What a ring holds

    @Test func sitRingKnowsItsSit() {
        let tree = rings([RingSource(date: ago(1), minutes: 10, catchFractions: [0.2, 0.5])])
        #expect(tree.count == 1)
        #expect(tree[0].start == ago(1))
        #expect(tree[0].minutes == 10)
        #expect(tree[0].sits == 1)
    }

    @Test func breakKnowsHowLongItLasted() {
        let tree = rings([RingSource(date: ago(6), minutes: 5, catchFractions: []),
                          RingSource(date: ago(2), minutes: 5, catchFractions: [])])
        let rest = tree.first { $0.kind == .dormant }
        // Sat six days ago and two days ago: three whole days between.
        #expect(rest?.restDays == 3)
        #expect(rest?.describe(calendar: calendar).hasPrefix("3 days of rest") == true)
    }

    @Test func monthRingAddsUpItsSits() {
        let march = calendar.date(from: DateComponents(year: 2022, month: 3, day: 4, hour: 8))!
        let tree = rings([RingSource(date: march, minutes: 10, catchFractions: [0.1]),
                          RingSource(date: march.addingTimeInterval(86_400), minutes: 20, catchFractions: [0.2, 0.3])])
        let month = tree.first { $0.span == .month && $0.kind == .growth }
        #expect(month?.sits == 2)
        #expect(month?.minutes == 30)
        #expect(month?.returns == 3)
        #expect(month?.start == calendar.dateInterval(of: .month, for: march)?.start)
    }

    // MARK: Tapping a ring

    @Test func tapFindsTheRingUnderIt() {
        let tree = rings((1...5).map { RingSource(date: ago($0), minutes: 10, catchFractions: []) })
        let size = CGSize(width: 300, height: 300)
        let scale = TreeRingView.scale(size: size, rings: tree, shape: .all)
        for (index, ring) in tree.enumerated() {
            // Straight up from the centre, halfway through the ring.
            let r = (ring.inner + ring.outer) / 2 * scale
            let angle = -Double.pi / 2
            let factor = 1 + TrunkShape.all.lobes.reduce(0) { $0 + $1.amplitude * sin(Double($1.count) * angle + $1.phase) }
            let point = CGPoint(x: 150, y: 150 - r * factor)
            #expect(TreeRingView.ring(at: point, in: size, rings: tree, shape: .all) == index)
        }
        #expect(TreeRingView.ring(at: CGPoint(x: 150, y: 150), in: size, rings: tree, shape: .all) == nil)
        #expect(TreeRingView.ring(at: CGPoint(x: 0, y: 0), in: size, rings: tree, shape: .all) == nil)
    }

    // MARK: Shapes and clocks

    @Test func blendEndsAtEitherShape() {
        let box = TrunkShape.of(.box), scan = TrunkShape.of(.bodyScan)
        #expect(TrunkShape.blend(box, scan, by: 0) == box)
        #expect(TrunkShape.blend(box, scan, by: 1) == scan)
        let half = TrunkShape.blend(box, scan, by: 0.5)
        #expect(half.lobes.count == box.lobes.count + scan.lobes.count)
        #expect(abs(half.lobes.reduce(0) { $0 + abs($1.amplitude) }
                    - (box.lobes + scan.lobes).reduce(0) { $0 + abs($1.amplitude) } / 2) < 1e-12)
    }

    @Test func clockRunsEachChangeFromItsStart() {
        #expect(RingClock.progress(0) == 1)
        #expect(RingClock.progress(3) == 1)
        #expect(abs(RingClock.progress(3.25) - 0.25) < 1e-9)
        #expect(abs(RingClock.progress(0.999) - 0.999) < 1e-9)
    }

    // MARK: Launch, requests and the widget

    @Test func rippleplaysInFullOncePerDay() {
        #expect(LaunchPolicy.playsInFull(lastFull: nil, now: now, calendar: calendar))
        #expect(!LaunchPolicy.playsInFull(lastFull: now.addingTimeInterval(-3_600), now: now, calendar: calendar))
        #expect(LaunchPolicy.playsInFull(lastFull: ago(1), now: now, calendar: calendar))
    }

    @Test func requestedSitIsTakenOnceWhileFresh() throws {
        let defaults = try #require(UserDefaults(suiteName: "PendingSitTests"))
        defaults.removePersistentDomain(forName: "PendingSitTests")
        PendingSit.request(practice: "box", minutes: 10, at: now, defaults: defaults)
        #expect(PendingSit.take(now: now.addingTimeInterval(5), defaults: defaults)
                == PendingSit.Request(practice: "box", minutes: 10, at: now))
        #expect(PendingSit.take(now: now.addingTimeInterval(6), defaults: defaults) == nil)

        PendingSit.request(practice: nil, minutes: nil, at: now, defaults: defaults)
        #expect(PendingSit.take(now: now.addingTimeInterval(PendingSit.freshSeconds + 1), defaults: defaults) == nil)
    }

    @Test func practiceOptionsMatchTheModes() {
        #expect(Set(PracticeOption.allCases.map(\.rawValue)) == Set(SessionMode.allCases.map(\.rawValue)))
    }

    @Test func widgetInvitesWithoutCountingMissedDays() {
        func line(_ date: Date?) -> String? {
            TreeSummary(sits: 1, practiceTime: "", counts: "", lastSitAt: date).lastSatLine(now: now, calendar: calendar)
        }
        #expect(line(now.addingTimeInterval(-60)) == "Sat today")
        #expect(line(nil) == nil)
        #expect(line(ago(30)) == nil)
        #expect(line(ago(3))?.hasPrefix("Last sat ") == true)
    }
}
