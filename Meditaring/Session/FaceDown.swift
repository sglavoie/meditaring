import CoreMotion

/// Decides from the accelerometer whether the phone lies face down. Pure, so it can be tested.
///
/// It reads gravity, not light, so a dark room makes no difference. The screen's axis points out
/// of the glass: lying face up, gravity reads -1 g along it; face down, +1 g. Both ways need the
/// reading held for a moment, so a fumble or a bump never flips the sound, and turning it back up
/// is noticed sooner than setting it down, so the sound returns as soon as the phone is picked up.
struct FaceDownDetector {
    /// Gravity along the screen's axis, in g, beyond which the phone counts as face down:
    /// within about 30° of flat.
    static let downThreshold = 0.85
    /// Below this it's no longer face down: tilted up past about 50°. The gap between the two
    /// keeps a phone resting on a slightly uneven cushion from flickering in and out.
    static let upThreshold = 0.6
    /// How long it must lie face down before the sit falls silent.
    static let settleSeconds = 1.0
    /// How long it must be turned up before the sound comes back.
    static let liftSeconds = 0.4

    private(set) var isFaceDown = false
    /// When the reading first disagreed with `isFaceDown`, while it keeps disagreeing.
    private var since: Double?

    /// Feeds one reading taken at `time` seconds. Returns the new state when it changes.
    mutating func update(gravityZ z: Double, at time: Double) -> Bool? {
        let disagrees = isFaceDown ? z < Self.upThreshold : z > Self.downThreshold
        guard disagrees else {
            since = nil
            return nil
        }
        let start = since ?? time
        since = start
        guard time - start >= (isFaceDown ? Self.liftSeconds : Self.settleSeconds) else { return nil }
        isFaceDown.toggle()
        since = nil
        return isFaceDown
    }
}

/// Watches the accelerometer during a sit and reports when the phone is laid face down or picked up.
/// Needs no permission. It does nothing where there's no accelerometer, like the simulator.
@MainActor
final class FaceDownWatcher {
    private let motion = CMMotionManager()
    private var detector = FaceDownDetector()

    var isFaceDown: Bool { detector.isFaceDown }

    func start(onChange: @escaping @MainActor (Bool) -> Void) {
        guard motion.isAccelerometerAvailable, !motion.isAccelerometerActive else { return }
        detector = FaceDownDetector()
        // Ten readings a second is plenty to notice a turn, and costs next to nothing.
        motion.accelerometerUpdateInterval = 0.1
        motion.startAccelerometerUpdates(to: .main) { [weak self] data, _ in
            guard let data else { return }
            MainActor.assumeIsolated {
                guard let self else { return }
                if let faceDown = self.detector.update(gravityZ: data.acceleration.z, at: data.timestamp) {
                    onChange(faceDown)
                }
            }
        }
    }

    func stop() {
        motion.stopAccelerometerUpdates()
        detector = FaceDownDetector()
    }
}
