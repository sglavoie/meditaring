import Foundation
import Testing
@testable import Meditaring

/// Today's ring waiting on the tree, and the year's returns played back as its tune.
struct WaitingRingTests {
    var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 9))!
    }

    func record(_ date: Date, returns: Int) -> SitRecord {
        SitRecord(date: date, seconds: 600, returns: returns, mode: .natural, completed: true)
    }

    /// The tree drawn with room for today's ring is drawn at the scale it will have once that ring
    /// has grown, so the summary's ring lands where the waiting line was.
    @Test func theWaitingLineIsWhereTheRingWillGrow() {
        let size = CGSize(width: 300, height: 300)
        let sources = (0..<60).map { day in
            RingSource(date: Date(timeIntervalSince1970: 1_800_000_000 + Double(day) * 86_400), minutes: 10, catchFractions: [])
        }
        let now = Date(timeIntervalSince1970: 1_800_000_000 + 59 * 86_400 + 3600)
        let before = RingLayout.rings(for: Array(sources.dropLast()), now: now)
        let after = RingLayout.rings(for: sources, now: now)
        let width = RingLayout.growthWidth(minutes: 10)
        let waiting = TreeRingView.scale(size: size, rings: before, shape: .all, reserve: width)
        let grown = TreeRingView.scale(size: size, rings: after, shape: .all)
        #expect(abs(waiting - grown) / grown < 0.001)
        // Without the reserve the tree would be drawn larger, and jump as its ring grew.
        #expect(TreeRingView.scale(size: size, rings: before, shape: .all) > waiting)
    }

    /// A young tree is drawn at its true size, so the reserve doesn't shrink it.
    @Test func aYoungTreeKeepsItsSizeWhileItWaits() {
        let size = CGSize(width: 300, height: 300)
        let rings = RingLayout.rings(for: [RingSource(date: .now, minutes: 5, catchFractions: [])])
        #expect(TreeRingView.scale(size: size, rings: rings, shape: .all, reserve: 5)
                == TreeRingView.scale(size: size, rings: rings, shape: .all))
    }

    @Test func aYearsTuneRestsWhereItWasntSatAndClimbsWithItsReturns() {
        let start = date(2025, 1, 1), end = date(2026, 1, 1)
        let tune = YearOfRings.tune(of: [record(date(2025, 1, 3), returns: 1),
                                         record(date(2025, 6, 20), returns: 9),
                                         record(date(2025, 12, 28), returns: 5)],
                                    from: start, to: end)
        let notes = tune.compactMap { $0 }
        let rests = tune.count - notes.count
        #expect(tune.count == YearOfRings.tuneSlices)
        #expect(notes == [0, 9, 5])
        #expect(tune[0] == 0 && tune[tune.count - 1] == 5)
        #expect(rests == YearOfRings.tuneSlices - 3)
    }

    @Test func aYearOfEvenSitsRocksBetweenTwoNotes() {
        let tune = YearOfRings.tune(of: [record(date(2025, 1, 3), returns: 2), record(date(2025, 1, 20), returns: 2)],
                                    from: date(2025, 1, 1), to: date(2026, 1, 1))
        let notes = Set(tune.compactMap { $0 })
        #expect(notes.isSubset(of: [2, 4]))
    }

    @Test func theLaunchSoundIsShort() {
        let wav = LaunchSound.ripple()
        // 16-bit mono at 44.1 kHz, with its 44-byte header: under six seconds.
        #expect(wav.count > 44 && Double(wav.count - 44) / 2 / 44_100 < 6)
    }

    @Test func theLaunchSoundRingsOutToSilence() {
        let wav = LaunchSound.ripple()
        let samples = wav.dropFirst(44).withUnsafeBytes { Array($0.bindMemory(to: Int16.self)) }
        // Its last half second stays below -50 dBFS, so the end is never heard as a cut.
        let peak = samples.suffix(22_050).map { abs(Int($0)) }.max() ?? 0
        #expect(peak < 104)
    }

    @Test func theLaunchSoundSwellsOnceAndEasesAway() {
        let wav = LaunchSound.ripple()
        let samples = wav.dropFirst(44).withUnsafeBytes { Array($0.bindMemory(to: Int16.self)) }
        // Its loudness in 50 ms steps: once past the loudest, every step is quieter than the one
        // before, with no pulse or dip that would be heard as a stutter.
        let step = 2_205
        let levels = stride(from: 0, to: samples.count - step, by: step).map { start in
            (samples[start..<start + step].reduce(0.0) { $0 + Double($1) * Double($1) } / Double(step)).squareRoot()
        }
        let loudest = levels.indices.max { levels[$0] < levels[$1] } ?? 0
        #expect(loudest < 6)
        for i in (loudest + 1)..<levels.count where levels[i - 1] > 30 {
            #expect(levels[i] < levels[i - 1], "louder again at \(Double(i) * 0.05) s")
        }
    }
}
