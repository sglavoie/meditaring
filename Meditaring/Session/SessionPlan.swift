import Foundation

/// One cyclic sigh: a long nasal inhale, a short top-up inhale, then a long, slow exhale.
struct BreathPattern: Sendable, Equatable {
    var inhale: Double = 3
    var topUp: Double = 1
    var exhale: Double = 6

    var cycle: Double { inhale + topUp + exhale }
}

enum BreathPhase: Sendable, Equatable {
    /// `open` is unpaced breathing: the meditator breathes however they like.
    case settling, open, inhale, topUp, exhale, finished
}

struct BreathMoment: Sendable, Equatable {
    var phase: BreathPhase
    /// Zero-based index of the current breath; equals `cycles` once finished. Always 0 when unpaced.
    var cycleIndex: Int
    /// Progress through the current phase, 0...1.
    var progress: Double
}

/// The whole session as a pure function of elapsed time, so the audio thread and the UI
/// can each derive the same breath from the same clock without sharing mutable state.
struct SessionPlan: Sendable, Equatable {
    /// Nil for an unpaced sit, which lasts exactly the chosen length.
    var pattern: BreathPattern?
    /// Paced breaths in the sit; 0 when unpaced.
    var cycles: Int
    /// Quiet seconds before the first breath, to put the phone down and close your eyes.
    var leadIn: Double
    var breathingDuration: Double

    init(minutes: Int, pattern: BreathPattern?, leadIn: Double = 6) {
        self.pattern = pattern
        self.leadIn = leadIn
        let seconds = Double(minutes) * 60
        if let pattern {
            // Paced sits round up to whole breaths so they never end mid-exhale.
            cycles = max(1, Int((seconds / pattern.cycle).rounded(.up)))
            breathingDuration = Double(cycles) * pattern.cycle
        } else {
            cycles = 0
            breathingDuration = max(1, seconds)
        }
    }

    init(minutes: Int, mode: SessionMode) {
        self.init(minutes: minutes, pattern: mode.pattern)
    }

    var totalDuration: Double { leadIn + breathingDuration }

    func moment(at t: Double) -> BreathMoment {
        if t < leadIn {
            return BreathMoment(phase: .settling, cycleIndex: 0, progress: max(0, t) / leadIn)
        }
        let breathing = t - leadIn
        guard breathing < breathingDuration else {
            return BreathMoment(phase: .finished, cycleIndex: cycles, progress: 1)
        }
        guard let pattern else {
            return BreathMoment(phase: .open, cycleIndex: 0, progress: breathing / breathingDuration)
        }
        let index = min(cycles - 1, Int(breathing / pattern.cycle))
        var within = breathing - Double(index) * pattern.cycle
        if within < pattern.inhale {
            return BreathMoment(phase: .inhale, cycleIndex: index, progress: within / pattern.inhale)
        }
        within -= pattern.inhale
        if within < pattern.topUp {
            return BreathMoment(phase: .topUp, cycleIndex: index, progress: within / pattern.topUp)
        }
        within -= pattern.topUp
        return BreathMoment(phase: .exhale, cycleIndex: index, progress: min(1, within / pattern.exhale))
    }
}

/// Moments the meditator noticed they had drifted and came back, as seconds since the session began.
struct CatchLog: Sendable, Equatable {
    /// Presses closer together than this count once, so a fumbled double-tap isn't two returns.
    var minimumSpacing: Double = 0.8
    private(set) var offsets: [Double] = []

    /// Returns whether the catch was recorded.
    @discardableResult
    mutating func record(at t: Double) -> Bool {
        if let last = offsets.last, t - last < minimumSpacing { return false }
        offsets.append(t)
        return true
    }
}
