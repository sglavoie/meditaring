import Foundation

enum BreathPhase: Sendable, Equatable {
    /// `open` is unpaced breathing: the meditator breathes however they like.
    /// `holdIn` holds with full lungs, `holdOut` with empty ones.
    /// `overtime` follows the bell when the meditator chose to keep sitting: unpaced, until they end it.
    /// `focus` rests attention on one of a practice's focuses, as `BreathMoment.focus` says which.
    /// `closing` turns to good wishes for all beings in the last minutes before the bell.
    case settling, open, inhale, topUp, holdIn, exhale, holdOut, focus, closing, overtime, finished

    /// Whether this is a step of a paced breath, which its tones, recordings or taps mark.
    var isBreathStep: Bool {
        switch self {
        case .inhale, .topUp, .holdIn, .exhale, .holdOut: true
        case .settling, .open, .focus, .closing, .overtime, .finished: false
        }
    }
}

struct BreathStep: Sendable, Equatable {
    var phase: BreathPhase
    var seconds: Double
}

/// One breath, as the steps it walks through in order.
struct BreathPattern: Sendable, Equatable {
    /// Never empty, and every step lasts longer than zero.
    let steps: [BreathStep]

    /// Steps of zero length are dropped, so a box with no holds is plain paced breathing.
    init(_ steps: [BreathStep]) {
        let kept = steps.filter { $0.seconds > 0 }
        self.steps = kept.isEmpty ? [BreathStep(phase: .inhale, seconds: 1)] : kept
    }

    var cycle: Double { steps.reduce(0) { $0 + $1.seconds } }

    /// A long nasal inhale, a short top-up inhale, then a long, slow exhale.
    static func cyclicSigh(inhale: Double = 3, topUp: Double = 1, exhale: Double = 6) -> BreathPattern {
        BreathPattern([BreathStep(phase: .inhale, seconds: inhale),
                       BreathStep(phase: .topUp, seconds: topUp),
                       BreathStep(phase: .exhale, seconds: exhale)])
    }

    static func cyclicSigh(_ timing: SighTiming) -> BreathPattern {
        cyclicSigh(inhale: Double(timing.inhale), topUp: Double(SighTiming.topUp), exhale: Double(timing.exhale))
    }

    static func box(_ timing: BoxTiming) -> BreathPattern {
        BreathPattern([BreathStep(phase: .inhale, seconds: Double(timing.inhale)),
                       BreathStep(phase: .holdIn, seconds: Double(timing.holdIn)),
                       BreathStep(phase: .exhale, seconds: Double(timing.exhale)),
                       BreathStep(phase: .holdOut, seconds: Double(timing.holdOut))])
    }
}

/// The four counts of box breathing, in whole seconds. Persisted as "in,hold,out,hold".
struct BoxTiming: Sendable, Equatable, RawRepresentable {
    static let storageKey = "boxTiming"
    static let breathRange = 2...10
    static let holdRange = 0...10

    var inhale = 4
    var holdIn = 4
    var exhale = 4
    var holdOut = 4

    init() {}

    init(inhale: Int, holdIn: Int, exhale: Int, holdOut: Int) {
        self.inhale = inhale
        self.holdIn = holdIn
        self.exhale = exhale
        self.holdOut = holdOut
    }

    init?(rawValue: String) {
        let counts = rawValue.split(separator: ",").compactMap { Int($0) }
        guard counts.count == 4,
              Self.breathRange.contains(counts[0]), Self.holdRange.contains(counts[1]),
              Self.breathRange.contains(counts[2]), Self.holdRange.contains(counts[3]) else { return nil }
        self.init(inhale: counts[0], holdIn: counts[1], exhale: counts[2], holdOut: counts[3])
    }

    var rawValue: String { "\(inhale),\(holdIn),\(exhale),\(holdOut)" }

    /// An exhale shorter than the inhale tends to rouse rather than calm.
    var exhaleIsShort: Bool { exhale < inhale }

    /// A hold longer than both breaths can leave the meditator short of air.
    var holdIsLong: Bool { max(holdIn, holdOut) > max(inhale, exhale) }
}

/// Counts box breathing is often set to, one tap away in its settings. Choosing one only sets the
/// four counts, which stay the meditator's to change.
enum BoxPreset: String, CaseIterable, Identifiable, Sendable {
    /// Four equal sides: the app's own counts.
    case box
    /// Six slow breaths a minute with no holds, the pace slow-breathing research most often studies.
    case resonance
    /// In for 4, hold for 7, out for 8, as it's taught for winding down.
    case fourSevenEight

    var id: String { rawValue }

    var timing: BoxTiming {
        switch self {
        case .box: BoxTiming()
        case .resonance: BoxTiming(inhale: 5, holdIn: 0, exhale: 5, holdOut: 0)
        case .fourSevenEight: BoxTiming(inhale: 4, holdIn: 7, exhale: 8, holdOut: 0)
        }
    }

    var title: String {
        switch self {
        case .box: String(localized: "Box", comment: "Box breathing settings, Presets: the even four-part count, 4 · 4 · 4 · 4")
        case .resonance: String(localized: "Resonance", comment: "Box breathing settings, Presets: six slow breaths a minute with no holds, 5 · 0 · 5 · 0; the name slow-breathing research gives that pace")
        case .fourSevenEight: String(localized: "4-7-8", comment: "Box breathing settings, Presets: in 4, hold 7, out 8, as the technique is known; use the name it goes by in your language")
        }
    }

    var detail: String {
        switch self {
        case .box: String(localized: "4 · 4 · 4 · 4. Even and steady, with holds.", comment: "Box breathing settings, Presets: under Box; the counts in seconds, in, hold, out, hold")
        case .resonance: String(localized: "5 · 0 · 5 · 0. Six slow breaths a minute, no holds.", comment: "Box breathing settings, Presets: under Resonance; the counts in seconds, in, hold, out, hold")
        case .fourSevenEight: String(localized: "4 · 7 · 8 · 0. A long hold and a longer breath out, to wind down.", comment: "Box breathing settings, Presets: under 4-7-8; the counts in seconds, in, hold, out, hold")
        }
    }

    /// The preset these counts are, if any.
    static func matching(_ timing: BoxTiming) -> BoxPreset? {
        allCases.first { $0.timing == timing }
    }
}

/// Counting breaths in Natural breath: one to ten, then one again. The count moves on at a pace
/// the meditator sets close to their own breath, so a soft bell can mark each count, rising from
/// one to ten, and taps can mark them too: a hard one at one, a soft one at the rest. Bells, taps or
/// both, never neither. Persisted as "on,seconds,bells,taps": "1,6,1,1".
struct BreathCounting: Sendable, Equatable, RawRepresentable {
    static let storageKey = "breathCounting"
    /// How far the count goes before it starts again at one.
    static let length = 10
    static let secondsRange = 3...15

    var isOn = false
    /// Seconds each count lasts: one breath, in and out.
    var seconds = 6
    /// Whether a soft bell rings at each count.
    var bells = true
    /// Whether taps mark the count: a hard one at one, a soft one at every other count. Off, the
    /// bells carry it, except when they can't be heard (a silent sit, the phone face down), when
    /// the taps take over anyway, so the count is never lost.
    var taps = true

    init() {}

    /// With neither bells nor taps asked for, the taps stay on: something has to mark the count.
    init(isOn: Bool, seconds: Int, bells: Bool, taps: Bool = true) {
        self.isOn = isOn
        self.seconds = seconds
        self.bells = bells
        self.taps = taps || !bells
    }

    /// Reads the three-part form from before taps could be turned off too, with taps on.
    init?(rawValue: String) {
        let parts = rawValue.split(separator: ",").compactMap { Int($0) }
        guard parts.count == 3 || parts.count == 4, (0...1).contains(parts[0]), Self.secondsRange.contains(parts[1]),
              parts.dropFirst(2).allSatisfy((0...1).contains) else { return nil }
        self.init(isOn: parts[0] == 1, seconds: parts[1], bells: parts[2] == 1, taps: parts.count == 3 || parts[3] == 1)
    }

    var rawValue: String { "\(isOn ? 1 : 0),\(seconds),\(bells ? 1 : 0),\(taps ? 1 : 0)" }

    /// The setting as it's saved. With no haptics on this device, the bells always mark the count,
    /// even if an iPhone left them off for taps alone.
    static func saved(defaults: UserDefaults = .standard, haptics: Bool = Hardware.hasHaptics) -> BreathCounting {
        var counting = defaults.string(forKey: storageKey).flatMap(BreathCounting.init(rawValue:)) ?? BreathCounting()
        if !haptics { counting.bells = true }
        return counting
    }

    /// How many counts a minute: 10 at 6 s each.
    var perMinute: Double { 60 / Double(seconds) }
}

/// The two counts of a cyclic sigh, in whole seconds: the first inhale and the long exhale.
/// The top-up between them is always a short sip. Persisted as "in,out".
struct SighTiming: Sendable, Equatable, RawRepresentable {
    static let storageKey = "sighTiming"
    static let inhaleRange = 2...6
    static let exhaleRange = 3...15
    static let topUp = 1

    var inhale = 3
    var exhale = 6

    init() {}

    init(inhale: Int, exhale: Int) {
        self.inhale = inhale
        self.exhale = exhale
    }

    init?(rawValue: String) {
        let counts = rawValue.split(separator: ",").compactMap { Int($0) }
        guard counts.count == 2, Self.inhaleRange.contains(counts[0]), Self.exhaleRange.contains(counts[1])
        else { return nil }
        self.init(inhale: counts[0], exhale: counts[1])
    }

    var rawValue: String { "\(inhale),\(exhale)" }

    var cycle: Int { inhale + Self.topUp + exhale }

    /// The sigh calms through its long exhale, so it should outlast both inhales together.
    var exhaleIsShort: Bool { exhale <= inhale + Self.topUp }
}

struct BreathMoment: Sendable, Equatable {
    var phase: BreathPhase
    /// Zero-based index of the current breath; equals `cycles` once finished. Always 0 when unpaced.
    var cycleIndex: Int
    /// Progress through the current phase, 0...1.
    var progress: Double
    /// Zero-based index of the current focus while the phase is `focus`; 0 otherwise. In a scan that
    /// sweeps, one of `SessionPlan.sweepDown`, `sweepUp` and `wholeBody`.
    var focus = 0
    /// The breath being counted, 1 to `BreathCounting.length`, while a counted sit is `open`; 0 otherwise.
    var count = 0
}
