import Foundation

/// The pauses of a running sit. Times are plain seconds so it stays a pure, testable value:
/// `offset` is sit time (which stops while paused), `now` is a wall clock that keeps going.
struct PauseLog: Sendable, Equatable {
    /// A pause resumed (or ended) sooner than this was a slip, not an interruption, so it isn't kept.
    static let accidentalSeconds = 5.0
    /// A sit paused this long ends on its own, keeping what was sat.
    static let limitSeconds = 30.0 * 60

    /// Every pause kept so far, including the open one while paused.
    private(set) var pauses: [SitPause] = []
    /// Wall-clock time the open pause began.
    private var openedAt: Double?

    var isPaused: Bool { openedAt != nil }
    var totalSeconds: Double { pauses.reduce(0) { $0 + $1.seconds } }

    /// Returns whether a pause began; it doesn't while one is already open.
    @discardableResult
    mutating func begin(at offset: Double, cause: PauseCause, now: Double) -> Bool {
        guard openedAt == nil else { return false }
        pauses.append(SitPause(offset: offset, seconds: 0, cause: cause))
        openedAt = now
        return true
    }

    /// How long the open pause has lasted; 0 when not paused.
    func current(now: Double) -> Double {
        openedAt.map { max(0, now - $0) } ?? 0
    }

    /// Brings the open pause's length up to `now`, so a save mid-pause records it.
    mutating func update(now: Double) {
        guard isPaused else { return }
        pauses[pauses.count - 1].seconds = current(now: now)
    }

    /// Closes the open pause, dropping it if it was too short to be an interruption.
    mutating func end(now: Double) {
        guard isPaused else { return }
        update(now: now)
        openedAt = nil
        if pauses[pauses.count - 1].seconds < Self.accidentalSeconds {
            pauses.removeLast()
        }
    }
}
