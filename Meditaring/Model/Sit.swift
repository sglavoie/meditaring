import Foundation
import SwiftData

/// One meditation session. Saved when it starts and updated as it goes,
/// so a sit survives the app being killed partway through.
@Model
final class Sit {
    var startedAt: Date
    var plannedSeconds: Double
    var sitSeconds: Double
    /// Seconds since the start of the sit at which the meditator caught themselves drifting.
    var catchOffsets: [Double]
    var completed: Bool
    /// Stored raw so SwiftData migrates older sits without a schema version. Every sit saved
    /// before modes existed was a cyclic sigh, hence the default.
    var modeRawValue: String = SessionMode.cyclicSigh.rawValue

    var mode: SessionMode {
        SessionMode(rawValue: modeRawValue) ?? .default
    }

    init(startedAt: Date, plannedSeconds: Double, mode: SessionMode) {
        self.startedAt = startedAt
        self.plannedSeconds = plannedSeconds
        modeRawValue = mode.rawValue
        sitSeconds = 0
        catchOffsets = []
        completed = false
    }

    /// Sits shorter than this are treated as accidental starts and don't grow a ring.
    static let minimumSeconds = 20.0

    var ringSource: RingSource {
        RingSource(date: startedAt,
                   minutes: sitSeconds / 60,
                   catchFractions: sitSeconds > 0 ? catchOffsets.map { $0 / sitSeconds } : [],
                   mode: mode)
    }
}
