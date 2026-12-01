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

/// The whole session as a pure function of elapsed time, so the audio thread and the UI
/// can each derive the same breath from the same clock without sharing mutable state.
struct SessionPlan: Sendable, Equatable {
    /// Nil for an unpaced sit, which lasts exactly the chosen length.
    var pattern: BreathPattern?
    /// Paced breaths in the sit; 0 when unpaced.
    var cycles: Int
    /// How many focuses an unpaced sit moves through, each for an equal share; 0 for none.
    var focuses: Int
    /// Quiet seconds before the first breath, to put the phone down and close your eyes.
    var leadIn: Double
    var breathingDuration: Double
    /// Whether the sit carries on past the bell, unpaced, until the meditator ends it.
    var continuesAfterBell: Bool
    /// Whether a soft bell marks each whole minute since the first breath.
    var minuteBells: Bool
    /// Whether the sit has no length: no bell to sit towards, it lasts until the meditator ends it,
    /// or until `openEndedLimit`, when the bell rings after all and the sit is kept.
    var isOpenEnded: Bool
    /// When the voice says the practice's `allowingReminder`, in seconds since the sit began; nil for none.
    var reminderAt: Double?
    /// Seconds each counted breath lasts, when an unpaced sit with no focuses counts its breaths; nil otherwise.
    var countSeconds: Double?
    /// Seconds each sweep of a body scan takes, one way, when it sweeps; nil when the sit moves
    /// through its focuses once, each for an equal share.
    var sweepSeconds: Double?
    /// Whether the focuses' bells fall from the first to the last rather than rise: a scan from the head down.
    var focusesFall: Bool
    /// Seconds of good wishes for all beings that close the sit, before the bell; 0 for none.
    var closeSeconds: Double

    /// The longest a sit carries on past the bell before it ends on its own and is kept.
    static let overtimeLimit = 60.0 * 60

    /// The longest an open-ended sit lasts before the bell rings and it ends on its own, so a sit
    /// left running doesn't grow a ring all day.
    static let openEndedLimit = 3.0 * 60 * 60

    /// A minute bell this close to the closing bell, either side, is left out so the two don't blur.
    static let minuteBellClearance = 10.0

    /// A sweeping scan's focuses, as `BreathMoment.focus` names them: down from the head, up from
    /// the feet, and the whole body at rest before the bell.
    static let sweepDown = 0, sweepUp = 1, wholeBody = 2
    static let sweepFocuses = 3
    /// How long a sweeping scan rests with the whole body before the bell, at most, and the most of
    /// the sit that rest takes.
    static let restSeconds = 60.0
    static let restShare = 0.25
    /// A sweep that would begin closer than this to the rest isn't begun: the one before carries on.
    static let sweepClearance = 15.0
    /// The most of a sit the closing wishes take, so a short sit is still mostly its practice.
    static let closeShare = 0.4

    /// `focuses` only applies to an unpaced sit: a paced one follows its breath instead.
    /// `reminder` asks for the allowing reminder halfway through; only an unpaced sit has one.
    /// Nil `minutes` makes the sit open-ended: it has no midway, so no reminder, and nothing to sit past.
    /// `countSeconds` counts the breaths at that pace; only an unpaced sit with no focuses counts them.
    /// `sweepSeconds` sweeps the focuses (an unpaced sit with some) head to feet and back at that
    /// pace instead of moving through them once; `focusesFall` has their bells fall rather than rise.
    /// `closeSeconds` closes an unpaced sit with that long of good wishes before the bell, never
    /// more than `closeShare` of it; an open-ended sit has no end to count back from, so it has none.
    init(minutes: Int?, pattern: BreathPattern?, focuses: Int = 0, leadIn: Double = 6,
         continuesAfterBell: Bool = false, minuteBells: Bool = false, reminder: Bool = false,
         countSeconds: Double? = nil, sweepSeconds: Double? = nil, focusesFall: Bool = false,
         closeSeconds: Double = 0) {
        self.pattern = pattern
        let sweeping = pattern == nil && focuses > 0 && (sweepSeconds ?? 0) > 0
        self.sweepSeconds = sweeping ? sweepSeconds : nil
        self.focuses = pattern == nil ? (sweeping ? Self.sweepFocuses : max(0, focuses)) : 0
        self.focusesFall = focusesFall && !sweeping && self.focuses > 1
        self.countSeconds = pattern == nil && self.focuses == 0 ? countSeconds.flatMap { $0 > 0 ? $0 : nil } : nil
        self.leadIn = leadIn
        isOpenEnded = minutes == nil
        self.continuesAfterBell = continuesAfterBell && minutes != nil
        self.minuteBells = minuteBells
        let seconds = minutes.map { Double($0) * 60 } ?? Self.openEndedLimit
        if let pattern {
            // Paced sits round up to whole breaths so they never end mid-exhale.
            cycles = max(1, Int((seconds / pattern.cycle).rounded(.up)))
            breathingDuration = Double(cycles) * pattern.cycle
        } else {
            cycles = 0
            breathingDuration = max(1, seconds)
        }
        self.closeSeconds = pattern == nil && minutes != nil && closeSeconds > 0
            ? min(closeSeconds, breathingDuration * Self.closeShare) : 0
        reminderAt = reminder && pattern == nil && minutes != nil
            ? leadIn + Self.reminderOffset(breathingDuration: breathingDuration, minuteBells: minuteBells)
            : nil
    }

    /// Halfway through the sit, moved on a little when a minute bell would ring at the same time,
    /// so the words never land on a bell.
    static func reminderOffset(breathingDuration: Double, minuteBells: Bool) -> Double {
        let half = breathingDuration / 2
        guard minuteBells else { return half }
        let minute = (half / 60).rounded() * 60
        guard minute > 0, abs(half - minute) < minuteBellClearance else { return half }
        return minute + reminderBellGap
    }

    /// How long after a minute bell the reminder comes, when it would have landed on one.
    static let reminderBellGap = 20.0

    var totalDuration: Double { leadIn + breathingDuration }

    /// The part of the breathing the practice itself has, before any closing wishes.
    var guidedDuration: Double { breathingDuration - closeSeconds }

    /// When the practice hands over to the closing wishes, or to the bell when there are none.
    var guidedEnd: Double { leadIn + guidedDuration }

    /// When the closing wishes begin; nil for a sit without them.
    var closeStart: Double? { closeSeconds > 0 ? guidedEnd : nil }

    /// How long a paced sit takes to let go of its breath before the bell. Its tones, recordings,
    /// taps and light fade over this stretch, so the bell lands on a breath the meditator takes at
    /// their own pace: the sit hands the breath back rather than a note after it asking for that.
    static let releaseSeconds = 75.0
    /// The most of a sit the release takes, so a short sit is still mostly paced.
    static let releaseShare = 0.25

    /// The release's length in this sit: none for an unpaced sit that doesn't count its breaths,
    /// nor an open-ended one, which has no bell to hand the breath back before. A counted sit lets
    /// its count go the same way, so the bell lands on a breath nobody is counting.
    var releaseDuration: Double {
        (pattern == nil && countSeconds == nil) || isOpenEnded ? 0
            : min(Self.releaseSeconds, guidedDuration * Self.releaseShare)
    }

    /// The count under way at `t`: its number, 1 to `BreathCounting.length`, its index since the
    /// first breath, and when it began. Nil when the sit doesn't count, and outside its breathing.
    func count(at t: Double) -> (number: Int, index: Int, start: Double)? {
        guard let countSeconds, t >= leadIn, t < guidedEnd else { return nil }
        let index = Int((t - leadIn) / countSeconds)
        return (Self.countNumber(index), index, leadIn + Double(index) * countSeconds)
    }

    /// The number said, or rung, for the count at `index` since the first breath: 1 to 10, then 1 again.
    static func countNumber(_ index: Int) -> Int { index % BreathCounting.length + 1 }

    /// How strongly the breath is cued at `t`: 1 until the release begins, easing down to 0 at the
    /// bell, or at the closing wishes, which the count hands the breath back before.
    func breathCue(at t: Double) -> Double {
        let left = guidedEnd - t
        guard releaseDuration > 0, left < releaseDuration else { return 1 }
        let x = max(0, left / releaseDuration)
        return x * x * (3 - 2 * x)
    }

    /// How long attention rests on each focus; 0 when the sit has none, or sweeps.
    var focusSeconds: Double { focuses > 0 && sweepSeconds == nil ? guidedDuration / Double(focuses) : 0 }

    /// How long a sweeping scan rests with the whole body before the bell: none when it's open-ended.
    var restDuration: Double {
        sweepSeconds == nil || isOpenEnded ? 0 : min(Self.restSeconds, guidedDuration * Self.restShare)
    }

    /// How many sweeps a sweeping scan makes before the whole body rests, the first one down: every
    /// one that would begin at least `sweepClearance` before the rest, and always one. 0 otherwise.
    var sweepCount: Int {
        guard let sweepSeconds else { return 0 }
        let span = guidedDuration - restDuration
        return max(1, Int(((span - Self.sweepClearance) / sweepSeconds).rounded(.up)))
    }

    /// One move of a sit through its focuses: where attention goes, when, and the bell that marks it.
    struct FocusMark: Sendable, Equatable {
        var start: Double
        /// What attention rests on from here: an index into the practice's focuses in the order the
        /// sit takes them, or for a sweeping scan one of `sweepDown`, `sweepUp` and `wholeBody`.
        var focus: Int
        /// Its bell's place among `bells`, the lowest first.
        var bell: Int
        var bells: Int
    }

    /// How many moves the sit makes through its focuses: one per focus, or one per sweep and the rest.
    var markCount: Int {
        sweepSeconds != nil ? sweepCount + (restDuration > 0 ? 1 : 0) : focuses
    }

    /// Move `index`, from the first; nil past the last. A sweep down is marked by a high bell, at
    /// the head, one up by a low one, at the feet, and the rest with the whole body by one between.
    func mark(_ index: Int) -> FocusMark? {
        guard index >= 0, index < markCount else { return nil }
        guard let sweepSeconds else {
            return FocusMark(start: leadIn + Double(index) * focusSeconds, focus: index,
                             bell: focusesFall ? focuses - 1 - index : index, bells: focuses)
        }
        if index == sweepCount {
            return FocusMark(start: guidedEnd - restDuration, focus: Self.wholeBody, bell: 1, bells: 3)
        }
        let down = index % 2 == 0
        return FocusMark(start: leadIn + Double(index) * sweepSeconds, focus: down ? Self.sweepDown : Self.sweepUp,
                         bell: down ? 2 : 0, bells: 3)
    }

    /// The move under way at `t`. Nil outside the focuses: before them, in the closing wishes, past the bell.
    func markIndex(at t: Double) -> Int? {
        guard markCount > 0, t >= leadIn, t < guidedEnd else { return nil }
        let into = t - leadIn
        guard let sweepSeconds else { return min(focuses - 1, Int(into / focusSeconds)) }
        if restDuration > 0, into >= guidedDuration - restDuration { return sweepCount }
        return min(sweepCount - 1, Int(into / sweepSeconds))
    }

    /// When the focus under way at `t` began, for timing its cue. Nil outside the focuses.
    func focusStart(at t: Double) -> Double? {
        markIndex(at: t).flatMap(mark)?.start
    }

    /// The latest minute bell due by `t`, as its minute (1 for the first) and when it rang.
    /// Nil before the first one, when minute bells are off, or when the latest one is left out:
    /// too close to the closing bell, or past it in a sit that ends there.
    func minuteBell(at t: Double) -> (minute: Int, time: Double)? {
        guard minuteBells, t >= leadIn else { return nil }
        let minute = Int((t - leadIn) / 60)
        let time = leadIn + Double(minute) * 60
        guard minute >= 1, abs(time - totalDuration) >= Self.minuteBellClearance,
              continuesAfterBell || time < totalDuration else { return nil }
        return (minute, time)
    }

    /// The sit's length once `elapsed` seconds have played: the whole of it, extra time included,
    /// when it carries on past the bell, otherwise never more than planned.
    func sitSeconds(elapsed: Double) -> Double {
        let end = continuesAfterBell ? totalDuration + Self.overtimeLimit : totalDuration
        return max(0, min(elapsed, end))
    }

    /// The part of a sit of `sitSeconds` sat after the bell.
    func extraSeconds(sitSeconds: Double) -> Double {
        continuesAfterBell ? max(0, sitSeconds - totalDuration) : 0
    }

    func moment(at t: Double) -> BreathMoment {
        if t < leadIn {
            return BreathMoment(phase: .settling, cycleIndex: 0, progress: max(0, t) / leadIn)
        }
        let breathing = t - leadIn
        guard breathing < breathingDuration else {
            return continuesAfterBell
                ? BreathMoment(phase: .overtime, cycleIndex: cycles, progress: 0)
                : BreathMoment(phase: .finished, cycleIndex: cycles, progress: 1)
        }
        if closeSeconds > 0, t >= guidedEnd {
            return BreathMoment(phase: .closing, cycleIndex: 0, progress: min(1, (t - guidedEnd) / closeSeconds))
        }
        guard let pattern else {
            guard let index = markIndex(at: t), let mark = mark(index) else {
                return BreathMoment(phase: .open, cycleIndex: 0, progress: breathing / guidedDuration,
                                    count: count(at: t)?.number ?? 0)
            }
            let end = self.mark(index + 1)?.start ?? guidedEnd
            return BreathMoment(phase: .focus, cycleIndex: 0, progress: min(1, (t - mark.start) / max(1e-9, end - mark.start)),
                                focus: mark.focus)
        }
        let index = min(cycles - 1, Int(breathing / pattern.cycle))
        var within = breathing - Double(index) * pattern.cycle
        for step in pattern.steps.dropLast() {
            if within < step.seconds {
                return BreathMoment(phase: step.phase, cycleIndex: index, progress: within / step.seconds)
            }
            within -= step.seconds
        }
        let last = pattern.steps[pattern.steps.count - 1]
        return BreathMoment(phase: last.phase, cycleIndex: index, progress: min(1, within / last.seconds))
    }
}

/// Moments the meditator noticed they had drifted and came back, as seconds since the session began.
struct CatchLog: Sendable, Equatable {
    /// Presses closer together than this count once, so a headset button pressed twice, or two
    /// taps just too slow to be a double tap, aren't two returns. A quick double tap on the glass
    /// takes back the last return instead (`undoLast()`).
    var minimumSpacing: Double = 0.8
    private(set) var offsets: [Double] = []
    /// Whether the last return can still be taken back. Only the last one can, once: after it's
    /// undone, another has to be marked before there's anything to undo.
    private(set) var canUndo = false

    /// Returns whether the catch was recorded.
    @discardableResult
    mutating func record(at t: Double) -> Bool {
        if let last = offsets.last, t - last < minimumSpacing { return false }
        offsets.append(t)
        canUndo = true
        return true
    }

    /// Takes back the last return, if it can still be. Returns whether one was.
    @discardableResult
    mutating func undoLast() -> Bool {
        guard canUndo, !offsets.isEmpty else { return false }
        offsets.removeLast()
        canUndo = false
        return true
    }

    /// `offsets` changed to hold `count` returns, for correcting a sit after the fact. Fewer keeps
    /// the earliest. More adds each one in the middle of the widest gap, so the marks on the ring
    /// stay spread through the sit.
    static func adjusted(_ offsets: [Double], to count: Int, duration: Double) -> [Double] {
        var result = offsets.sorted()
        guard count > result.count else { return Array(result.prefix(max(0, count))) }
        let end = max(duration, result.last ?? 0)
        while result.count < count {
            let bounds = [0] + result + [end]
            let widest = (0..<bounds.count - 1).max { bounds[$0 + 1] - bounds[$0] < bounds[$1 + 1] - bounds[$1] }!
            result.insert((bounds[widest] + bounds[widest + 1]) / 2, at: widest)
        }
        return result
    }
}
