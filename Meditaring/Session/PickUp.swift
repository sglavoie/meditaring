import CoreMotion

/// Decides from the accelerometer when the phone is picked up after the bell, so the summary waits
/// for the eyes to open rather than brightening the room on its own. Pure, so it can be tested.
///
/// It learns how the phone lies in the first moment after the bell, then waits for that to change:
/// tilted well away from it for a moment, as a hand lifting it does, or jolted, as a grab does. A
/// phone held in the hand through the sit drifts by a few degrees, well short of a pick up.
struct PickUpDetector {
    /// How long the phone's resting angle is learned for, from the first reading.
    static let learnSeconds = 0.5
    /// How far it must tilt from that angle to count as lifted.
    static let tiltDegrees = 20.0
    /// How long it must stay tilted, so a bump that rocks it back doesn't count.
    static let tiltSeconds = 0.25
    /// How far, in g, a reading must stray from gravity alone to count as a grab.
    static let jolt = 0.35

    private var start: Double?
    private var sum = SIMD3<Double>(repeating: 0)
    private var resting: SIMD3<Double>?
    private var tiltedSince: Double?
    private(set) var pickedUp = false

    /// Feeds one reading taken at `time` seconds. Returns true once, when the phone is picked up.
    mutating func update(_ g: SIMD3<Double>, at time: Double) -> Bool {
        guard !pickedUp else { return false }
        let magnitude = (g * g).sum().squareRoot()
        if abs(magnitude - 1) > Self.jolt {
            pickedUp = true
            return true
        }
        guard let resting else {
            let start = self.start ?? time
            self.start = start
            sum += g
            if time - start >= Self.learnSeconds { self.resting = sum / ((sum * sum).sum().squareRoot()) }
            return false
        }
        guard magnitude > 0 else { return false }
        let cosine = min(1, max(-1, (g / magnitude * resting).sum()))
        guard acos(cosine) * 180 / .pi > Self.tiltDegrees else {
            tiltedSince = nil
            return false
        }
        let since = tiltedSince ?? time
        tiltedSince = since
        guard time - since >= Self.tiltSeconds else { return false }
        pickedUp = true
        return true
    }
}

/// Watches the accelerometer after the bell and reports once when the phone is picked up.
/// Needs no permission. Does nothing where there's no accelerometer, like the simulator.
@MainActor
final class PickUpWatcher {
    private let motion = CMMotionManager()
    private var detector = PickUpDetector()

    func start(onPickUp: @escaping @MainActor () -> Void) {
        guard motion.isAccelerometerAvailable, !motion.isAccelerometerActive else { return }
        detector = PickUpDetector()
        motion.accelerometerUpdateInterval = 0.05
        motion.startAccelerometerUpdates(to: .main) { [weak self] data, _ in
            guard let data else { return }
            MainActor.assumeIsolated {
                guard let self else { return }
                let a = data.acceleration
                if self.detector.update(SIMD3(a.x, a.y, a.z), at: data.timestamp) {
                    self.stop()
                    onPickUp()
                }
            }
        }
    }

    func stop() {
        motion.stopAccelerometerUpdates()
    }
}
