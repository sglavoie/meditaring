import CoreHaptics

/// Every tap a sit makes: the breath cues, each return, and the closing taps.
///
/// Plays through Core Haptics rather than SwiftUI's `sensoryFeedback` or UIKit's feedback
/// generators. Those are meant for UI feedback, and iOS quietly drops them in cases that
/// matter here (System Haptics turned off, or while the app is holding a session for audio).
@MainActor
final class SessionHaptics {
    private var engine: CHHapticEngine?

    func start() {
        guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return }
        do {
            let engine = try CHHapticEngine()
            engine.playsHapticsOnly = true
            engine.isAutoShutdownEnabled = false
            try engine.start()
            self.engine = engine
        } catch {
            engine = nil
        }
    }

    func stop() {
        // Let any pattern still playing (the closing taps) finish first. Sendable, so it isn't
        // bound to the main actor: Core Haptics calls it on its own queue, and a main-actor
        // closure there traps.
        engine?.notifyWhenPlayersFinished { @Sendable _ in .stopEngine }
        engine = nil
    }

    /// The start of a breath step, or of a new focus. `strength` softens a breath being handed back
    /// before the bell (`SessionPlan.breathCue`); too soft to feel, the tap is left out.
    func cue(_ phase: BreathPhase, strength: Double = 1) {
        guard strength >= Self.faintest else { return }
        let taps = Self.taps(phase).map { ($0.0, $0.1 * Float(strength), $0.2) }
        if !taps.isEmpty { play(taps) }
    }

    /// The softest share of a tap worth playing: below it a tap is felt as a doubt, not a cue.
    static let faintest = 0.3

    /// One breath of `pattern` as a sit taps it, for feeling the cue before choosing it.
    func oneBreath(_ pattern: BreathPattern) {
        if engine == nil { start() }
        var at = 0.0
        var taps: [(Double, Float, Float)] = []
        for step in pattern.steps {
            taps += Self.taps(step.phase).map { ($0.0 + at, $0.1, $0.2) }
            at += step.seconds
        }
        play(taps)
    }

    /// What marks the start of `phase`, as (seconds from its start, intensity, sharpness).
    nonisolated static func taps(_ phase: BreathPhase) -> [(Double, Float, Float)] {
        switch phase {
        case .inhale: [(0, 0.7, 0.4)]
        case .topUp: [(0, 0.55, 0.6)]
        case .holdIn, .holdOut: [(0, 0.35, 0.3)]
        case .exhale: [(0, 0.5, 0.1)]
        // Two soft, rounded taps, slower and gentler than a return's.
        case .focus, .closing: [(0, 0.45, 0.15), (0.3, 0.35, 0.15)]
        case .settling, .open, .overtime, .finished: []
        }
    }

    /// The count back at one: a single hard, sharp tap, so the start of each round of ten is felt
    /// as plainly as it's heard.
    func countOne(strength: Double = 1) {
        guard strength >= Self.faintest else { return }
        play(Self.countOneTap.map { ($0.0, $0.1 * Float(strength), $0.2) })
    }

    /// The tap at one, felt in settings, where no sit has started the engine.
    func feelCountOne() {
        if engine == nil { start() }
        countOne()
    }

    /// Every count but one, when no bell is heard for it: one light, rounded tap, so the count
    /// can be followed in silence and the firm tap at one still stands out.
    func count(strength: Double = 1) {
        guard strength >= Self.faintest else { return }
        play(Self.countTap.map { ($0.0, $0.1 * Float(strength), $0.2) })
    }

    /// The light tap of a count, felt in settings, where no sit has started the engine.
    func feelCount() {
        if engine == nil { start() }
        count()
    }

    /// The count back at one: as firm as a tap gets, and sharp, so it can't be mistaken for the others.
    nonisolated static let countOneTap: [(Double, Float, Float)] = [(0, 1, 0.6)]
    /// The other counts: well under half as strong, and soft-edged.
    nonisolated static let countTap: [(Double, Float, Float)] = [(0, 0.4, 0.15)]

    /// Two crisp taps, unlike any breath cue.
    func returned() {
        play([(0, 1, 0.7), (0.12, 1, 0.7)])
    }

    /// A return when Vibration is its sound: a firm tap, then a soft buzz that fades away, so the
    /// return can be followed to stillness as a sound is followed to silence.
    func returnedFading() {
        guard let engine else { return }
        let fade = Self.returnFadeSeconds
        let events = [
            CHHapticEvent(eventType: .hapticTransient,
                          parameters: [CHHapticEventParameter(parameterID: .hapticIntensity, value: 1),
                                       CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.6)],
                          relativeTime: 0),
            CHHapticEvent(eventType: .hapticContinuous,
                          parameters: [CHHapticEventParameter(parameterID: .hapticIntensity, value: 0.7),
                                       CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.15)],
                          relativeTime: 0.04, duration: fade),
        ]
        // Falls away quickly at first, then lingers, as a struck sound does.
        let points = stride(from: 0.0, through: 1.0, by: 0.125).map { x in
            CHHapticParameterCurve.ControlPoint(relativeTime: 0.04 + x * fade, value: Float(pow(1 - x, 2.2)))
        }
        let curve = CHHapticParameterCurve(parameterID: .hapticIntensityControl, controlPoints: points, relativeTime: 0)
        do {
            try engine.start()
            try engine.makePlayer(with: CHHapticPattern(events: events, parameterCurves: [curve]))
                .start(atTime: CHHapticTimeImmediate)
        } catch {}
    }

    /// A return taken back, when it isn't heard.
    func undone() {
        play(Self.undoneTaps)
    }

    /// Two light, crisp taps close together, the second fainter: lighter than a return's, quicker
    /// and sharper than the soft pair felt as the phone is laid face down.
    nonisolated static let undoneTaps: [(Double, Float, Float)] = [(0, 0.6, 0.65), (0.1, 0.3, 0.65)]

    /// How long the vibration's buzz takes to fade away.
    static let returnFadeSeconds = 2.0

    /// Three taps fading away: the sit has stopped.
    func paused() {
        play([(0, 0.9, 0.2), (0.22, 0.6, 0.2), (0.44, 0.3, 0.2)])
    }

    /// Three taps growing: the sit carries on.
    func resumed() {
        play([(0, 0.3, 0.5), (0.18, 0.6, 0.5), (0.36, 0.9, 0.5)])
    }

    /// Two soft taps falling away: laid face down, the sit carries on in silence.
    func silenced() {
        play([(0, 0.6, 0.3), (0.2, 0.35, 0.3)])
    }

    /// Two soft taps rising: turned back up, the sound returns.
    func unsilenced() {
        play([(0, 0.35, 0.3), (0.2, 0.6, 0.3)])
    }

    /// Stands in for a minute bell: one soft, rounded tap.
    func minute() {
        play([(0, 0.45, 0.1)])
    }

    /// Stands in for the closing bell: three firm taps, unmistakable with eyes closed.
    func closing() {
        play([(0, 1, 0.4), (0.45, 1, 0.4), (0.9, 1, 0.4)])
    }

    /// Transient taps as (seconds from now, intensity, sharpness).
    private func play(_ taps: [(Double, Float, Float)]) {
        guard let engine else { return }
        let events = taps.map { time, intensity, sharpness in
            CHHapticEvent(eventType: .hapticTransient,
                          parameters: [CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
                                       CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness)],
                          relativeTime: time)
        }
        do {
            // The system stops the engine on interruptions and when the app is backgrounded;
            // starting a running engine is a no-op.
            try engine.start()
            try engine.makePlayer(with: CHHapticPattern(events: events, parameters: [])).start(atTime: CHHapticTimeImmediate)
        } catch {}
    }
}
