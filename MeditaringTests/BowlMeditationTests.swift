import AVFoundation
import Testing
@testable import Meditaring

struct BowlMeditationTests {
    static let rate = 48_000.0

    @Test(arguments: UInt64(1)...4)
    func sevenBowlsLargeToSmallInOnePentatonicScale(seed: UInt64) {
        let meditation = BowlMeditation(gain: 1, sampleRate: Self.rate, seed: seed, firstStrike: 1)
        let bowls = meditation.bowls
        #expect(bowls.map(\.size) == [.large, .large, .medium, .medium, .medium, .small, .small])
        #expect(bowls.map(\.pitch) == bowls.map(\.pitch).sorted(), "lowest first")
        let root = bowls[0].pitch
        // The root's range, give or take the few cents each bowl is off.
        #expect(root > 99 && root < 126)
        for bowl in bowls {
            // Within a few cents of a note of the scale, in some octave.
            let cents = (1_200 * log2(bowl.pitch / root)).truncatingRemainder(dividingBy: 1_200)
            let nearest = BowlMeditation.scale.map { 1_200 * log2($0) }
                .map { abs($0 - cents) }.min()!
            #expect(min(nearest, abs(1_200 - cents)) < 25, "\(bowl.pitch) Hz is \(cents) cents over the root")
        }
        // Spread round the listener: some on the left, some on the right, the large ones in the middle.
        #expect(bowls.contains { $0.side == .left })
        #expect(bowls.contains { $0.side == .right })
        #expect(bowls[0].side == .center)
    }

    @Test func eachSitHasItsOwnBowls() {
        let a = BowlMeditation(gain: 1, sampleRate: Self.rate, seed: 1, firstStrike: 1).bowls.map(\.pitch)
        let b = BowlMeditation(gain: 1, sampleRate: Self.rate, seed: 2, firstStrike: 1).bowls.map(\.pitch)
        #expect(a != b)
    }

    @Test func aStepIsAWholeToneOrLessButNotAnOctave() {
        #expect(BowlMeditation.stepApart(200, 225))
        #expect(BowlMeditation.stepApart(200, 450), "a ninth still rubs")
        #expect(!BowlMeditation.stepApart(200, 250), "a third")
        #expect(!BowlMeditation.stepApart(200, 300), "a fifth")
        #expect(!BowlMeditation.stepApart(200, 400), "an octave")
        #expect(!BowlMeditation.stepApart(200, 201), "a unison, a little off")
        #expect(!BowlMeditation.stepApart(110, 900), "too far apart to rub")
    }

    @Test func theSitOpensOnTheLargestBowl() {
        var meditation = BowlMeditation(gain: 1, sampleRate: Self.rate, seed: 7, firstStrike: 4.5)
        for _ in 0..<Int(4.4 * Self.rate) { #expect(meditation.next().sum == 0) }
        for _ in 0..<Int(0.2 * Self.rate) { _ = meditation.next() }
        #expect(meditation.strikeCount == 1)
        #expect(meditation.lastBowl == 0)
    }

    /// Plays 12 minutes of a meditation and checks every strike against the rules as it lands.
    @Test(arguments: UInt64(1)...3)
    func everyStrikeKeepsTheRules(seed: UInt64) {
        var meditation = BowlMeditation(gain: 1, sampleRate: Self.rate, seed: seed, firstStrike: 1)
        let count = meditation.bowls.count
        var strikes = 0
        var lastFrame = -1_000_000
        var lastBowl = -1
        var echoes = 0
        for frame in 0..<Int(12 * 60 * Self.rate) {
            _ = meditation.next()
            guard meditation.strikeCount != strikes else { continue }
            strikes = meditation.strikeCount
            let bowl = meditation.lastBowl
            let gap = Double(frame - lastFrame) / Self.rate
            let isEcho = bowl == lastBowl && meditation.bowls[bowl].size == .small
            if isEcho {
                echoes += 1
                #expect(gap >= 1.5)
            } else {
                #expect(bowl != lastBowl, "never the same bowl twice running, but for an echo")
                #expect(gap >= BowlMeditation.shortestGap - 0.01, "strike \(strikes) only \(gap) s after the last")
            }
            var heard = 0
            for other in 0..<count where other != bowl {
                let db = meditation.decibels(other)
                if meditation.clashes[bowl * count + other] {
                    #expect(db <= BowlMeditation.clashDB, "bowls \(bowl) and \(other) are a step apart, both loud")
                }
                if db > BowlMeditation.heardDB { heard += 1 }
            }
            #expect(heard <= BowlMeditation.mostHeard)
            lastFrame = frame
            lastBowl = bowl
        }
        // Lively enough to be a meditation, sparse enough to be calm: a strike every 7 to 15 s or so.
        #expect(strikes > 45 && strikes < 110, "\(strikes) strikes in 12 minutes")
        #expect(echoes > 0, "small bowls answer themselves now and then")
    }

    @Test(arguments: UInt64(1)...3)
    func itFallsTrulySilentNowAndThen(seed: UInt64) {
        var meditation = BowlMeditation(gain: 1, sampleRate: Self.rate, seed: seed, firstStrike: 1)
        var silentSince = 0
        var silences = 0
        var previous = 1.0
        for frame in 0..<Int(12 * 60 * Self.rate) {
            let s = meditation.next().sum
            if s == 0 && previous != 0 { silentSince = frame }
            if s != 0 && previous == 0 && Double(frame - silentSince) >= 3 * Self.rate { silences += 1 }
            previous = s
        }
        #expect(silences >= 2, "\(silences) silences of 3 s or more in 12 minutes")
    }

    @Test func itsBowlsComeFromBothSides() {
        var generator = NoiseGenerator(kind: .bowlMeditation, sampleRate: Self.rate, seed: 3, firstStrike: 1)
        var loudest = BowlSpread()
        for _ in 0..<Int(150 * Self.rate) {
            let s = generator.nextSpread()
            loudest.left = max(loudest.left, abs(s.left))
            loudest.center = max(loudest.center, abs(s.center))
            loudest.right = max(loudest.right, abs(s.right))
        }
        #expect(loudest.left > 0.5 && loudest.center > 0.5 && loudest.right > 0.5)
        // Every other sound plays wholly from the middle.
        var set = NoiseGenerator(kind: .bowlSet, sampleRate: Self.rate, seed: 3)
        for _ in 0..<Int(20 * Self.rate) {
            let s = set.nextSpread()
            #expect(s.left == 0 && s.right == 0)
        }
    }

    @Test func aSitPlaysItsSidesAsPartsOfTheirOwn() {
        let rate = Int(Self.rate)
        let plan = SessionPlan(minutes: 4, pattern: nil)
        let voice = CueVoice(plan: plan, clock: AudioClock(sampleRate: Self.rate),
                             background: BackgroundSound(kind: .bowlMeditation, volume: 1), backgroundSeed: 3)
        let stems = SitStem.allCases.map { _ in UnsafeMutablePointer<Float>.allocate(capacity: rate) }
        defer { stems.forEach { $0.deallocate() } }
        var heard = Set<SitStem>()
        for _ in 0..<200 where !heard.isSuperset(of: [.background, .bowlsLeft, .bowlsRight]) {
            voice.render(frameCount: rate, stems: stems)
            for stem in [SitStem.background, .bowlsLeft, .bowlsRight] where (0..<rate).contains(where: { stems[stem.rawValue][$0] != 0 }) {
                heard.insert(stem)
            }
        }
        #expect(heard.isSuperset(of: [.background, .bowlsLeft, .bowlsRight]), "heard \(heard)")
    }
}
