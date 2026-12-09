import Foundation

/// Where a bowl sits in the half circle of bowls behind the listener.
enum BowlSide: Int, Sendable {
    case left, center, right
}

/// One frame of the bowls, split by where they sit, so each side can be placed around the listener.
/// A sound that isn't spread plays wholly from the center.
struct BowlSpread {
    var left = 0.0, center = 0.0, right = 0.0

    var sum: Double { left + center + right }

    static func * (spread: BowlSpread, gain: Double) -> BowlSpread {
        BowlSpread(left: spread.left * gain, center: spread.center * gain, right: spread.right * gain)
    }
}

/// A singing bowl meditation that lasts as long as the sit: seven bowls, two large, three medium
/// and two small, played in short phrases chosen at random, so it never turns into a loop.
///
/// What keeps it from becoming a cacophony is a handful of rules, the ones a person playing bowls
/// keeps without thinking:
/// - Every bowl takes a note of one pentatonic scale over a root picked for the sit, each a few cents
///   off, as real bowls are. Bowl overtones aren't harmonic, so only the fundamentals have to agree.
/// - Two bowls a step apart are never both loud at once: one has faded well down before the other is struck.
/// - No more than three bowls are clearly heard at once, and the strikes never add up past a ceiling.
/// - A bowl isn't struck again until it's faded well down, except for a small bowl's soft echo.
/// - Strikes are never closer than a few seconds, never on a pulse, and large bowls are struck less
///   often and more fully than small ones, which are kept soft because they're piercing.
/// - Now and then everything is left to ring out to true silence before the next phrase.
///
/// Over the sit it opens on a large bowl, fills a little in the first minutes, and thins out into
/// longer silences after a quarter of an hour. Normalized to an RMS of about 1 over a long sit.
struct BowlMeditation {
    enum Size: Sendable {
        case large, medium, small
    }

    /// One bowl of the meditation and what the player knows of it.
    struct Voice {
        var bowl: StruckBowl
        let size: Size
        let side: BowlSide
        /// The fundamental, in hertz: what sets which bowls are a step apart.
        let pitch: Double
        /// How loud it rang at `levelAt` as a fraction of a full strike: an estimate from its
        /// lowest mode's decay, worked out when needed rather than every sample.
        var level = 0.0
        var levelAt = 0
        /// Frames for its lowest mode to fade by 60 dB.
        let ringFrames: Double
        /// When its hush ends, once it's begun; 0 while it isn't hushing.
        var hushEnds = 0
    }

    enum Phrase {
        /// One large bowl, left to ring far down before anything follows.
        case grounding
        /// A few medium bowls in turn, moving mostly by step, like a slow melody.
        case conversation
        /// A few soft small bowls over a lower one still ringing.
        case shimmer
        /// Nothing struck until everything has rung out to silence, and a little after.
        case rest
    }

    var voices: ContiguousArray<Voice>
    /// Whether bowl i and bowl j are a step apart, for i * count + j.
    let clashes: [Bool]
    /// One bit per bowl: set while it rings, clear once it has faded below hearing and been hushed
    /// to silence, when it isn't worked out at all. Bits rather than a flag on each bowl, since
    /// reading through a whole bowl every sample is slow in unoptimized debug builds.
    var awake = 0
    /// One bit per bowl on the left, and on the right; the rest sit in the middle.
    private let leftBowls: Int
    private let rightBowls: Int
    var random: SplitMix64
    let sampleRate: Double
    private let gain: Double
    var frame = 0
    var nextStrike: Int
    private var striking = true
    /// When every bowl is hushed after the meditation is left to fall silent; negative while not due.
    private var hushAllAt = -1

    var phrase = Phrase.grounding
    /// Strikes left in this phrase; none at first, so the first strike begins the opening phrase.
    var strikesLeft = 0
    var lastPhrases: (Phrase?, Phrase?) = (nil, nil)
    /// For a rest: whether the bowls have rung out yet, and the silence after has begun.
    var restSettled = false
    /// The bowl struck last, -1 before the first.
    var lastBowl = -1
    /// How many strikes so far.
    var strikeCount = 0
    /// A small bowl's soft echo, due next: the bowl and how hard.
    var echo: (bowl: Int, strength: Double)?

    // The faint touch of the mallet on the rim, under the ringing.
    var touchLeft = 0
    var touchLevel = 0.0
    private var touchSmooth = 0.0
    var touchSide = BowlSide.center
    let touchFrames: Int
    private let touchLowPass: Double

    /// The scale every bowl's note is taken from, as ratios to the root: a major pentatonic.
    static let scale = [1.0, 9.0 / 8, 5.0 / 4, 3.0 / 2, 5.0 / 3]
    /// The root, the large bowl's pitch, is picked for each sit in this range, in hertz.
    static let roots = 100.0...125.0
    /// The shortest time between two strikes, in seconds, besides a small bowl's echo.
    static let shortestGap = 3.5
    /// How many bowls may be clearly heard at once, besides the one being struck.
    static let mostHeard = 3
    /// Clearly heard: within this many decibels of a full strike.
    static let heardDB = -30.0
    /// A bowl isn't struck while one a step away rings louder than this.
    static let clashDB = -18.0
    /// Nor struck again until it has faded below this.
    static let restrikeDB = -20.0
    /// Below this a bowl is hushed and left still, so a bowl no one hears costs nothing.
    static let sleepDB = -66.0
    /// How long that hush takes.
    static let hushSeconds = 1.0
    /// The most the bowls may add up to, as summed squared levels of full strikes.
    static let ceiling = 1.6

    /// `firstStrike` is in seconds: the meditation is silent until then, when a large bowl opens it.
    init(gain: Double, sampleRate: Double, seed: UInt64, firstStrike: Double) {
        self.gain = gain
        self.sampleRate = sampleRate
        var random = SplitMix64(seed: seed)
        let root = Self.roots.lowerBound + (Self.roots.upperBound - Self.roots.lowerBound) * random.unit()

        // Degrees of the scale, counted up from the root across octaves: degree 5 is the octave.
        func pitch(_ degree: Int) -> Double {
            let octave = degree / Self.scale.count
            let cents = (random.unit() * 2 - 1) * 12
            return root * Self.scale[degree % Self.scale.count] * pow(2, Double(octave)) * pow(2, cents / 1_200)
        }
        func pick(_ count: Int, from degrees: [Int]) -> [Int] {
            var left = degrees
            var picked: [Int] = []
            for _ in 0..<count { picked.append(left.remove(at: random.int(in: 0...(left.count - 1)))) }
            return picked.sorted()
        }
        // Two large bowls: the root and the fifth above it. Three medium in the octave above.
        // Two small in the octave above that, kept from its lowest notes, so they stay clear of the mediums.
        let mediums = pick(3, from: [5, 6, 7, 8, 9])
        let smalls = pick(2, from: [12, 13, 14, 15])
        // Large bowls in the middle, lows being hard to place anyway; the rest spread either side.
        var mediumSides: [BowlSide] = [.left, .center, .right]
        var shuffled: [BowlSide] = []
        while !mediumSides.isEmpty { shuffled.append(mediumSides.remove(at: random.int(in: 0...(mediumSides.count - 1)))) }
        let smallLeftFirst = random.chance(0.5)
        let plan: [(Size, Int, BowlSide)] = [
            (.large, 0, .center), (.large, 3, random.chance(0.5) ? .left : .right),
            (.medium, mediums[0], shuffled[0]), (.medium, mediums[1], shuffled[1]), (.medium, mediums[2], shuffled[2]),
            (.small, smalls[0], smallLeftFirst ? .left : .right), (.small, smalls[1], smallLeftFirst ? .right : .left),
        ]
        var voices = ContiguousArray<Voice>()
        voices.reserveCapacity(plan.count)
        for (index, (size, degree, side)) in plan.enumerated() {
            let f = pitch(degree)
            let shape = BowlShape.tuned(Self.template(size), to: f, random: &random)
            // Listeners at different places around each bowl, so their beating differs too.
            let bowl = StruckBowl(shape: shape, sampleRate: sampleRate, listener: 0.37 + 0.83 * Double(index))
            voices.append(Voice(bowl: bowl, size: size, side: side, pitch: f,
                                ringFrames: shape.ringSeconds[0] * sampleRate))
        }
        var clashes: [Bool] = []
        for a in voices {
            for b in voices {
                clashes.append(Self.stepApart(a.pitch, b.pitch))
            }
        }
        self.voices = voices
        self.clashes = clashes
        var left = 0, right = 0
        for (i, voice) in voices.enumerated() {
            if voice.side == .left { left |= 1 << i }
            if voice.side == .right { right |= 1 << i }
        }
        leftBowls = left
        rightBowls = right
        self.random = random
        ringOutSeconds = (voices.map { $0.ringFrames / sampleRate }.max() ?? 0) * Self.sleepDB / -60 + Self.hushSeconds
        touchFrames = Int(0.012 * sampleRate)
        touchLowPass = 1 - exp(-2 * .pi * 2_400 / sampleRate)
        nextStrike = max(1, Int(firstStrike * sampleRate))
    }

    private static func template(_ size: Size) -> BowlShape {
        switch size {
        case .large: .large
        case .medium: .medium
        case .small: .small
        }
    }

    /// Whether two pitches are a step apart, a whole tone or less, in the same octave or the next.
    /// A unison or an octave isn't a step; a third, fourth or fifth sounds well with a bowl.
    static func stepApart(_ a: Double, _ b: Double) -> Bool {
        let semitones = abs(12 * log2(b / a))
        guard semitones < 24 else { return false }
        let within = semitones.truncatingRemainder(dividingBy: 12)
        let distance = min(within, 12 - within)
        return distance > 0.6 && distance < 2.6 && semitones > 0.6
    }

    /// How long the bowls take to fall silent once they're no longer struck, at most.
    let ringOutSeconds: Double

    /// Strikes no more: whatever is ringing rings on until it fades, then hushes to silence.
    mutating func fallSilent() {
        guard striking else { return }
        striking = false
        hushAllAt = frame + Int((ringOutSeconds - Self.hushSeconds) * sampleRate)
    }

    /// How many bowls there are, and each one's size, pitch and side, for the tests.
    var bowls: [(size: Size, pitch: Double, side: BowlSide)] {
        voices.map { ($0.size, $0.pitch, $0.side) }
    }

    mutating func next() -> BowlSpread {
        if striking && frame >= nextStrike { strikeDue() }
        if frame == hushAllAt {
            for i in voices.indices where isAwake(i) && voices[i].hushEnds == 0 {
                voices[i].bowl.hush(seconds: Self.hushSeconds)
                voices[i].hushEnds = frame + Int(Self.hushSeconds * sampleRate)
            }
        }
        // Now and then, rather than every sample: a bowl faded below hearing is hushed, then left still.
        if frame & 1_023 == 0 { settle() }
        var spread = BowlSpread()
        if awake != 0 {
            let awake = awake, left = leftBowls, right = rightBowls
            voices.withUnsafeMutableBufferPointer { voices in
                guard let base = voices.baseAddress else { return }
                var i = 0
                while i < voices.count {
                    let bit = 1 << i
                    if awake & bit != 0 {
                        let sample = (base + i).pointee.bowl.next()
                        if left & bit != 0 {
                            spread.left += sample
                        } else if right & bit != 0 {
                            spread.right += sample
                        } else {
                            spread.center += sample
                        }
                    }
                    i += 1
                }
            }
        }
        if touchLeft > 0 {
            let fade = Double(touchLeft) / Double(touchFrames)
            touchLeft -= 1
            touchSmooth += touchLowPass * ((random.unit() * 2 - 1) - touchSmooth)
            let touch = touchLevel * fade * fade * touchSmooth
            switch touchSide {
            case .left: spread.left += touch
            case .center: spread.center += touch
            case .right: spread.right += touch
            }
        }
        frame += 1
        return spread * gain
    }

    private mutating func settle() {
        for i in voices.indices where isAwake(i) {
            if voices[i].hushEnds > 0 {
                if frame >= voices[i].hushEnds {
                    awake &= ~(1 << i)
                    voices[i].hushEnds = 0
                }
            } else if decibels(i) < Self.sleepDB {
                voices[i].bowl.hush(seconds: Self.hushSeconds)
                voices[i].hushEnds = frame + Int(Self.hushSeconds * sampleRate)
            }
        }
    }

    private func isAwake(_ i: Int) -> Bool {
        awake & (1 << i) != 0
    }

    /// How loud bowl i rings now, as a fraction of a full strike.
    func level(_ i: Int) -> Double {
        guard isAwake(i) else { return 0 }
        return voices[i].level * pow(10, -3 * Double(frame - voices[i].levelAt) / voices[i].ringFrames)
    }

    /// How loud bowl i rings now, in decibels from a full strike, as the player judges it.
    func decibels(_ i: Int) -> Double {
        let level = level(i)
        return level > 0 ? 20 * log10(level) : -.infinity
    }
}
