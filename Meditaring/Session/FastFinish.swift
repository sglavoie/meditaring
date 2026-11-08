import Foundation

/// A dev-only shortcut for testing the end of a sit: a sit of `minutes` starts this many seconds
/// before its end, so the bell, the summary and any time after the bell come within seconds.
///
/// Only the dev variant (`just device-dev`, `just sim-dev`) sets `MeditaringFastFinishSeconds`
/// in its Info.plist, so real sits always start from the beginning.
enum FastFinish {
    /// The sit length that skips ahead. Any other length plays in full, even in the dev variant.
    static let minutes = 3

    static var configuredSeconds: Double? {
        let raw = Bundle.main.object(forInfoDictionaryKey: "MeditaringFastFinishSeconds") as? String
        return raw.flatMap(Double.init).flatMap { $0 > 0 ? $0 : nil }
    }

    /// Where the sit's clock starts: `secondsLeft` before the end of a sit of `minutes`, else 0.
    /// An open-ended sit (nil `minutes`) always starts from the beginning.
    static func startAt(minutes: Int?, plan: SessionPlan, secondsLeft: Double? = configuredSeconds) -> Double {
        guard minutes == Self.minutes, let secondsLeft else { return 0 }
        return max(0, plan.totalDuration - secondsLeft)
    }
}
