import AVFoundation
import Testing
@testable import Meditaring

/// The first sit from the introduction, the summary that waits for the eyes to open, and the sounds
/// placed around the listener.
struct FirstMinuteTests {
    // MARK: Picked up after the bell

    /// Feeds `seconds` of one reading, twenty a second, from `start`; returns whether it was picked up.
    private func feed(_ detector: inout PickUpDetector, _ g: SIMD3<Double>, from start: Double, seconds: Double) -> Bool {
        var picked = false
        var t = start
        while t < start + seconds {
            if detector.update(g, at: t) { picked = true }
            t += 0.05
        }
        return picked
    }

    /// Gravity for a phone lying flat on its back, tilted `degrees` about its width.
    private func tilted(_ degrees: Double) -> SIMD3<Double> {
        let r = degrees * .pi / 180
        return SIMD3(0, -sin(r), -cos(r))
    }

    @Test func aPhoneLeftLyingIsNeverPickedUp() {
        var detector = PickUpDetector()
        #expect(!feed(&detector, tilted(0), from: 0, seconds: 60))
    }

    @Test func liftingThePhoneTowardsTheFaceBringsUpTheSummary() {
        var detector = PickUpDetector()
        #expect(!feed(&detector, tilted(0), from: 0, seconds: 1))
        #expect(feed(&detector, tilted(40), from: 1, seconds: 1))
    }

    @Test func aBumpThatRocksItBackDoesNot() {
        var detector = PickUpDetector()
        #expect(!feed(&detector, tilted(0), from: 0, seconds: 1))
        #expect(!feed(&detector, tilted(30), from: 1, seconds: 0.15))
        #expect(!feed(&detector, tilted(0), from: 1.15, seconds: 2))
    }

    @Test func aPhoneHeldInTheHandDriftsWithoutCounting() {
        var detector = PickUpDetector()
        #expect(!feed(&detector, tilted(50), from: 0, seconds: 1))
        #expect(!feed(&detector, tilted(58), from: 1, seconds: 5))
        #expect(!feed(&detector, tilted(44), from: 6, seconds: 5))
    }

    @Test func turningUpAPhoneLaidFaceDownCounts() {
        var detector = PickUpDetector()
        #expect(!feed(&detector, SIMD3(0, 0, 1), from: 0, seconds: 1))
        #expect(feed(&detector, tilted(30), from: 1, seconds: 1))
    }

    @Test func aGrabCountsAtOnceAndOnlyOnce() {
        var detector = PickUpDetector()
        #expect(!feed(&detector, tilted(0), from: 0, seconds: 1))
        let grabbed = detector.update(SIMD3(0.3, 0.2, -1.5), at: 1)
        let again = detector.update(SIMD3(0.3, 0.2, -1.5), at: 1.05)
        #expect(grabbed)
        #expect(!again)
        #expect(!feed(&detector, tilted(60), from: 1.1, seconds: 1))
    }

    // MARK: The first sit

    @Test func theFirstSitIsAMinuteOfTheNaturalBreath() {
        #expect(IntroView.firstSitMinutes == 1)
        // Nothing to follow, so the eyes can close as the welcome asks: no paced breath, no focuses.
        #expect(IntroView.firstSitMode == .natural)
        #expect(IntroView.firstSitMode.pattern() == nil)
        #expect(IntroView.firstSitMode.focuses.isEmpty)
        // Long enough to keep, so it grows the tree's first ring.
        let plan = SessionPlan(minutes: IntroView.firstSitMinutes, pattern: IntroView.firstSitMode.pattern())
        #expect(plan.totalDuration - plan.leadIn >= Sit.minimumSeconds)
    }

    // MARK: Sounds placed around you

    private static let rate = 8_000.0

    /// A minute of the cyclic sigh with minute bells, through its closing bell, and a return now and then.
    private func voice() -> (CueVoice, AudioClock, frames: Int) {
        let plan = SessionPlan(minutes: 1, pattern: SessionMode.cyclicSigh.pattern(), minuteBells: true)
        let clock = AudioClock(sampleRate: Self.rate)
        let voice = CueVoice(plan: plan, clock: clock, background: BackgroundSound(kind: .off))
        return (voice, clock, Int((plan.totalDuration + 6) * Self.rate))
    }

    private func mono(_ voice: CueVoice, frames: Int) -> [Float] {
        let format = AVAudioFormat(standardFormatWithSampleRate: Self.rate, channels: 1)!
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames))!
        buffer.frameLength = AVAudioFrameCount(frames)
        voice.render(frameCount: frames, into: UnsafeMutableAudioBufferListPointer(buffer.mutableAudioBufferList))
        return Array(UnsafeBufferPointer(start: buffer.floatChannelData![0], count: frames))
    }

    /// Renders in blocks of `block`, asking for a return at each frame in `returns`.
    private func blocks(_ frames: Int, _ block: Int, returns: [Int], clock: AudioClock, _ render: (Int, Int) -> Void) {
        var done = 0
        while done < frames {
            let count = min(block, frames - done)
            if returns.contains(where: { $0 >= done && $0 < done + count }) { clock.chimeRequests.add(1, ordering: .relaxed) }
            render(done, count)
            done += count
        }
    }

    @Test func thePartsOfASitAddUpToTheSitAsItAlwaysPlayed() {
        let returns = [Int(20 * Self.rate), Int(41 * Self.rate)]
        let (whole, wholeClock, frames) = voice()
        var expected = [Float](repeating: 0, count: frames)
        blocks(frames, 512, returns: returns, clock: wholeClock) { start, count in
            let part = mono(whole, frames: count)
            expected.replaceSubrange(start..<start + count, with: part)
        }
        let (split, splitClock, _) = voice()
        let stems = SitStem.allCases.map { _ in UnsafeMutablePointer<Float>.allocate(capacity: 512) }
        defer { stems.forEach { $0.deallocate() } }
        var summed = [Float](repeating: 0, count: frames)
        blocks(frames, 512, returns: returns, clock: splitClock) { start, count in
            split.render(frameCount: count, stems: stems)
            for i in 0..<count { summed[start + i] = stems.reduce(0) { $0 + $1[i] } }
        }
        let worst = zip(expected, summed).map { abs($0 - $1) }.max() ?? 1
        #expect(worst < 1e-5)
        // Every part was there: the breath, the bell and the returns all made a sound.
        #expect(expected.contains { abs($0) > 0.01 })
        #expect(splitClock.elapsed == wholeClock.elapsed)
    }

    @Test func eachNodeReadsItsOwnPartWhicheverIsPulledFirst() {
        let (direct, _, frames) = voice()
        let length = min(frames, Int(30 * Self.rate))
        let reference = SitStem.allCases.map { _ in UnsafeMutablePointer<Float>.allocate(capacity: length) }
        defer { reference.forEach { $0.deallocate() } }
        direct.render(frameCount: length, stems: reference)

        let (pulled, clock, _) = voice()
        let splitter = StemSplitter(voice: pulled)
        let out = UnsafeMutablePointer<Float>.allocate(capacity: 4_096)
        defer { out.deallocate() }
        var read = Array(repeating: 0, count: SitStem.allCases.count)
        var worst: Float = 0
        // Uneven sizes and a turning order, as a render thread might ask.
        let sizes = [256, 1_024, 333, 4_096, 512, 97]
        var turn = 0
        while read.min()! < length - 4_096 {
            let order = turn % 2 == 0 ? SitStem.allCases : SitStem.allCases.reversed()
            for stem in order {
                let size = sizes[(turn + stem.rawValue) % sizes.count]
                splitter.pull(stem, frameCount: size, into: out)
                for i in 0..<size { worst = max(worst, abs(out[i] - reference[stem.rawValue][read[stem.rawValue] + i])) }
                read[stem.rawValue] += size
            }
            turn += 1
        }
        #expect(worst < 1e-6)
        // Rendered once, however many parts read it: the clock went no further than the furthest read.
        #expect(Int(clock.elapsed * Self.rate) <= read.max()! + StemSplitter.chunk)
    }

    @Test func theRoomStaysPutAsTheHeadTurnsTheShortWayRound() {
        #expect(SpatialSound.listenerYaw(headYaw: 0.5, from: 0.5) == 0)
        #expect(abs(SpatialSound.listenerYaw(headYaw: .pi / 2, from: 0) - 90) < 1e-4)
        // From just left of behind to just right of it is a small turn, not nearly a whole one.
        #expect(abs(SpatialSound.listenerYaw(headYaw: -3.1, from: 3.1) - 4.77) < 0.1)
    }

    @Test func everyPartIsPlacedAtTheSameDistanceAndTheBowlBehind() {
        for kind in [BackgroundSound.Kind.bowl, .bowlMeditation, .pink] {
            for stem in SitStem.allCases {
                let p = SpatialSound.position(stem, background: kind)
                let distance = (p.x * p.x + p.y * p.y + p.z * p.z).squareRoot()
                #expect(abs(distance - 1) < 0.02)
            }
        }
        #expect(SpatialSound.position(.background, background: .bowl).z > 0)
        #expect(SpatialSound.position(.bells, background: .off).x > 0)
        #expect(SpatialSound.position(.returns, background: .off).x < 0)
        #expect(!SpatialSound.isPlaced(.background, background: .pink))
        #expect(SpatialSound.isPlaced(.background, background: .bowl))
        // Only a meditation spreads its bowls, in a half circle around the back.
        #expect(!SpatialSound.isPlaced(.bowlsLeft, background: .bowlSet))
        #expect(SpatialSound.isPlaced(.bowlsLeft, background: .bowlMeditation))
        #expect(SpatialSound.isPlaced(.bowlsRight, background: .bowlMeditation))
        let left = SpatialSound.position(.bowlsLeft, background: .bowlMeditation)
        let middle = SpatialSound.position(.background, background: .bowlMeditation)
        let right = SpatialSound.position(.bowlsRight, background: .bowlMeditation)
        #expect(left.x < 0 && right.x > 0 && left.z > 0 && right.z > 0)
        #expect(abs(middle.x) < 0.01 && middle.z > 0.9)
    }

    // MARK: Defaults

    @Test func theTapHintGoesOnItsOwnOnceTheGesturesAreKnown() {
        #expect(!SitTextBrightness.retiresHint(sitsKept: 9, retired: false))
        #expect(SitTextBrightness.retiresHint(sitsKept: 10, retired: false))
        // Only once: turned back on afterwards, it stays on.
        #expect(!SitTextBrightness.retiresHint(sitsKept: 40, retired: true))
    }

    @Test func howYouFeelWaitsUntilItIsTurnedOn() {
        #expect(!Mood.ratingsDefault)
    }
}
