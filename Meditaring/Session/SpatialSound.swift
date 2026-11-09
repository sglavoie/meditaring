import AVFoundation
import CoreMotion

/// The parts a sit's sound is split into, so each can be placed around the listener. A bowl
/// meditation's bowls sit on either side as well as behind, so its left and right bowls are parts
/// of their own, silent for every other sound.
enum SitStem: Int, CaseIterable {
    case breath, voice, bells, returns, background, bowlsLeft, bowlsRight
}

/// With headphones, the sit's sounds sit around the meditator rather than inside the head: the
/// breath just in front, the voice a little to the left of it, the bells ahead and to the right,
/// low as if on the floor, a return close by on the left, and a bowl behind. A bowl meditation's
/// bowls sit in a half circle around the back, from the left to the right. With AirPods that
/// track the head, they can also stay where they are in the room as the head turns.
/// The phone's own speaker plays the sit as before.
enum SpatialSound {
    /// `@AppStorage` key for placing the sounds around the listener with headphones.
    static let key = "spatialSound"
    /// On from the start: it needs no permission and changes nothing on the phone's speaker.
    static let defaultOn = true
    /// `@AppStorage` key for keeping the sounds still in the room as the head turns.
    static let followsHeadKey = "spatialFollowsHead"

    static func isOn(defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: key) as? Bool ?? defaultOn
    }

    /// Whether the sounds stay put as the head turns: only when asked for and motion is allowed,
    /// so a sit never stops to ask for it.
    static func followsHead(defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: followsHeadKey) && CMHeadphoneMotionManager.authorizationStatus() == .authorized
    }

    /// Whether motion was refused, or can't be allowed, so following the head can't be turned on here.
    static var motionRefused: Bool {
        [.denied, .restricted].contains(CMHeadphoneMotionManager.authorizationStatus())
    }

    /// Where each part sits, as a direction from the listener: x to the right, y up, and z
    /// behind, so ahead is negative z. All at the same distance, so none is louder for being nearer.
    static func position(_ stem: SitStem, background: BackgroundSound.Kind) -> AVAudio3DPoint {
        let (x, y, z): (Float, Float, Float) = switch stem {
        case .breath: (0, 0, -1)
        case .voice: (-0.26, 0.05, -0.96)
        case .bells: (0.56, -0.26, -0.79)
        case .returns: (-0.68, -0.12, -0.72)
        case .background:
            background.spreadsBowls ? (0, -0.24, 0.97) : background.isBowl ? (-0.42, -0.2, 0.88) : (0, 0, -1)
        case .bowlsLeft: (-0.9, -0.22, 0.38)
        case .bowlsRight: (0.9, -0.22, 0.38)
        }
        return AVAudio3DPoint(x: x, y: y, z: z)
    }

    /// How much of each part is heard in the room's reverb: the bells most, as struck things ring in a room.
    static func reverbBlend(_ stem: SitStem) -> Float {
        switch stem {
        case .bells: 0.32
        case .returns: 0.22
        case .background, .bowlsLeft, .bowlsRight: 0.18
        case .voice: 0.06
        case .breath: 0
        }
    }

    /// Whether a part is placed at all. A noise or a pure tone fills the space rather than coming
    /// from somewhere, so it plays unplaced; a bowl is struck in one place. The side parts carry
    /// only a meditation's bowls.
    static func isPlaced(_ stem: SitStem, background: BackgroundSound.Kind) -> Bool {
        switch stem {
        case .background: background.isBowl
        case .bowlsLeft, .bowlsRight: background.spreadsBowls
        default: true
        }
    }

    /// Whether the audio goes to headphones, where sounds can be placed; a speaker can't place them.
    static func headphonesConnected(_ route: AVAudioSessionRouteDescription = AVAudioSession.sharedInstance().currentRoute) -> Bool {
        route.outputs.contains { [.headphones, .bluetoothA2DP, .bluetoothLE].contains($0.portType) }
    }

    /// The listener's yaw, in degrees, for a head turned `yaw` radians from where it faced as the
    /// sit began. Turning the head left turns the listener left, so the sounds stay put in the room.
    static func listenerYaw(headYaw yaw: Double, from start: Double) -> Float {
        var turn = (yaw - start) * 180 / .pi
        // The shorter way round, so a turn across the back doesn't spin the room.
        while turn > 180 { turn -= 360 }
        while turn < -180 { turn += 360 }
        return Float(turn * headYawSign)
    }

    /// CoreMotion's yaw and the audio's both turn counter-clockwise seen from above. If a device
    /// ever showed the room turning with the head, this is the one place to flip it.
    static let headYawSign = 1.0
}

/// Lets several audio nodes play the parts of one render: whichever part is asked for first
/// renders the next frames of all of them, and each part then reads its own copy at its own pace.
/// Used only by the render thread, which pulls every node in turn, so it needs no locks.
final class StemSplitter: @unchecked Sendable {
    /// How many frames each part keeps: far more than any render asks for at once.
    static let capacity = 16_384
    /// The most frames rendered at a time.
    static let chunk = 4_096

    private let voice: CueVoice
    private let rings: [UnsafeMutablePointer<Float>]
    private let scratch: [UnsafeMutablePointer<Float>]
    /// Frames rendered so far, of every part.
    private var written = 0
    /// Frames each part has played so far.
    private var read: [Int]

    init(voice: CueVoice) {
        self.voice = voice
        rings = SitStem.allCases.map { _ in
            let ring = UnsafeMutablePointer<Float>.allocate(capacity: Self.capacity)
            ring.initialize(repeating: 0, count: Self.capacity)
            return ring
        }
        scratch = SitStem.allCases.map { _ in
            let buffer = UnsafeMutablePointer<Float>.allocate(capacity: Self.chunk)
            buffer.initialize(repeating: 0, count: Self.chunk)
            return buffer
        }
        read = Array(repeating: 0, count: SitStem.allCases.count)
    }

    deinit {
        rings.forEach { $0.deallocate() }
        scratch.forEach { $0.deallocate() }
    }

    /// Fills `out` with the next `frameCount` frames of `stem`, rendering more of the sit if this
    /// part has caught up with what's been rendered.
    func pull(_ stem: SitStem, frameCount: Int, into out: UnsafeMutablePointer<Float>) {
        let index = stem.rawValue
        // A part left far behind (a node that went unpulled) skips ahead rather than replay stale sound.
        if written - read[index] > Self.capacity - Self.chunk { read[index] = written }
        while written - read[index] < frameCount {
            let frames = min(Self.chunk, frameCount - (written - read[index]))
            voice.render(frameCount: frames, stems: scratch)
            for part in rings.indices {
                copy(from: scratch[part], count: frames, toRing: rings[part], at: written)
            }
            written += frames
        }
        var position = read[index] % Self.capacity
        var left = frameCount
        var into = out
        while left > 0 {
            let run = min(left, Self.capacity - position)
            into.update(from: rings[index] + position, count: run)
            into += run
            left -= run
            position = 0
        }
        read[index] += frameCount
    }

    private func copy(from source: UnsafeMutablePointer<Float>, count: Int, toRing ring: UnsafeMutablePointer<Float>, at start: Int) {
        let position = start % Self.capacity
        let first = min(count, Self.capacity - position)
        (ring + position).update(from: source, count: first)
        if first < count { ring.update(from: source + first, count: count - first) }
    }
}

/// Follows the meditator's head through AirPods that can, and turns the listener with it, so the
/// sounds stay where they are in the room. Starts only once motion is allowed.
@MainActor
final class HeadTracker {
    private let motion = CMHeadphoneMotionManager()
    private var start: Double?

    func start(turning environment: AVAudioEnvironmentNode) {
        guard motion.isDeviceMotionAvailable, !motion.isDeviceMotionActive else { return }
        start = nil
        motion.startDeviceMotionUpdates(to: .main) { [weak self, weak environment] data, _ in
            guard let data else { return }
            MainActor.assumeIsolated {
                guard let self, let environment else { return }
                let yaw = data.attitude.yaw
                // Ahead is wherever the head faced as the sit began.
                let start = self.start ?? yaw
                self.start = start
                environment.listenerAngularOrientation = AVAudio3DAngularOrientation(
                    yaw: SpatialSound.listenerYaw(headYaw: yaw, from: start), pitch: 0, roll: 0)
            }
        }
    }

    func stop() {
        motion.stopDeviceMotionUpdates()
    }

    /// Asks once for motion, from Settings, so a sit never has to. Calls back once, with whether it's allowed.
    static func requestAccess(_ done: @escaping @MainActor (Bool) -> Void) {
        switch CMHeadphoneMotionManager.authorizationStatus() {
        case .authorized: return done(true)
        case .denied, .restricted: return done(false)
        default: MotionRequest(done: done).ask()
        }
    }
}

/// One question for motion: starting updates is what asks, and the answer is read off the status.
@MainActor
private final class MotionRequest {
    private let motion = CMHeadphoneMotionManager()
    private var done: (@MainActor (Bool) -> Void)?

    init(done: @escaping @MainActor (Bool) -> Void) {
        self.done = done
    }

    func ask() {
        motion.startDeviceMotionUpdates(to: .main) { _, _ in
            MainActor.assumeIsolated { self.answered() }
        }
        // Without AirPods connected no update may arrive, so the status is also watched for a minute;
        // holding `self` keeps the request alive until then.
        Task { @MainActor in
            for _ in 0..<60 where done != nil {
                try? await Task.sleep(for: .seconds(1))
                if CMHeadphoneMotionManager.authorizationStatus() != .notDetermined { answered() }
            }
            motion.stopDeviceMotionUpdates()
            done = nil
        }
    }

    private func answered() {
        guard let done else { return }
        self.done = nil
        motion.stopDeviceMotionUpdates()
        done(CMHeadphoneMotionManager.authorizationStatus() == .authorized)
    }
}
