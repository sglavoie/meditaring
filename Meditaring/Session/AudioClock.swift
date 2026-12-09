import Synchronization

/// The bridge between the main actor and the audio render thread. Only atomics cross it.
final class AudioClock: Sendable {
    let sampleRate: Double
    let framesRendered = Atomic<Int>(0)
    let chimeRequests = Atomic<Int>(0)
    /// Each one plays the sound of a return taken back.
    let undoRequests = Atomic<Int>(0)
    /// Each one stops the newest return's ring, quickly, as that return is taken back.
    let cutRequests = Atomic<Int>(0)
    /// While set, the voice fades to silence and stops counting frames, so the sit's time stands still.
    let paused = Atomic<Bool>(false)
    /// Set once the sit has ended early: everything fades out gently before the engine stops.
    let ending = Atomic<Bool>(false)
    /// While set, the sit carries on in silence: everything fades out but keeps playing underneath,
    /// and the clock keeps counting, so the sound comes back mid-breath. For a phone laid face down.
    let muted = Atomic<Bool>(false)

    init(sampleRate: Double) {
        self.sampleRate = sampleRate
    }

    /// Seconds of session audio actually played. This is the session's source of truth for time,
    /// so the session naturally pauses while audio is interrupted (a phone call, Siri).
    var elapsed: Double {
        Double(framesRendered.load(ordering: .relaxed)) / sampleRate
    }
}
