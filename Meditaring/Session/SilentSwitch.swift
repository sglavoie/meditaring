import AudioToolbox
import AVFoundation
import Foundation
import os

/// Whether the phone's ring/silent switch is set to silent, asked just before a sit begins.
///
/// iOS has no API for the switch, so this plays a short, silent system sound: system sounds obey
/// the switch, and a silenced one reports it has finished at once instead of after its length.
/// A sit itself plays through the switch (its audio session is `.playback`), which is why the
/// meditator is offered haptics only rather than left to find out with the first tone.
enum SilentSwitch {
    /// How long the probe lasts when it's heard. Short, since the sit waits on it.
    static let probeSeconds = 0.3
    /// Finishing sooner than this means the sound was never played.
    static let silencedBelow = 0.1
    /// Given up on after this long, taken as not silent so a sit is never held back.
    static let timeout = Duration.seconds(1)

    /// Whether a probe that finished after `elapsed` seconds was silenced by the switch.
    static func isSilenced(elapsed: Double) -> Bool { elapsed < silencedBelow }

    /// Whether the phone is on silent and its own speaker would play the sit. With headphones or a
    /// speaker connected, the switch doesn't decide what is heard, so the answer is false.
    @MainActor static func isOn() async -> Bool {
        guard playsThroughPhone else { return false }
        #if DEBUG
        // A muted run plays nothing, so the switch can't matter; and on a simulator the probe never
        // reports back, so every sit would wait out the timeout first (scripts/app-store-preview.sh).
        if DebugAudio.muted { return false }
        #endif
        return await probeIsSilenced()
    }

    /// Plays the probe and says whether it was silenced, whatever the route.
    @MainActor static func probeIsSilenced() async -> Bool {
        guard let sound = probe else { return false }
        let finish = Finish()
        let start = ContinuousClock.now
        return await withCheckedContinuation { continuation in
            finish.continuation = continuation
            // AudioToolbox calls this on its own queue: written here it would take the main actor's
            // isolation and trap there, so it's marked as free to run anywhere.
            AudioServicesPlaySystemSoundWithCompletion(sound) { @Sendable in
                finish.resume(isSilenced(elapsed: start.duration(to: .now) / .seconds(1)))
            }
            Task {
                try? await Task.sleep(for: timeout)
                finish.resume(false)
            }
        }
    }

    /// Whether the sit's sound would come from the phone itself, where the switch applies.
    private static var playsThroughPhone: Bool {
        let outputs = AVAudioSession.sharedInstance().currentRoute.outputs
        return !outputs.isEmpty && outputs.allSatisfy { [.builtInSpeaker, .builtInReceiver].contains($0.portType) }
    }

    /// The probe, written once as a file of silence: a system sound has to be one.
    @MainActor private static let probe: SystemSoundID? = {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("silent-switch-probe.wav")
        guard (try? wav(seconds: probeSeconds).write(to: url)) != nil else { return nil }
        var id: SystemSoundID = 0
        guard AudioServicesCreateSystemSoundID(url as CFURL, &id) == kAudioServicesNoError else { return nil }
        return id
    }()

    /// A mono, 16-bit WAV file of silence.
    static func wav(seconds: Double, sampleRate: Int = 44_100) -> Data {
        let bytes = Int((seconds * Double(sampleRate)).rounded()) * 2
        var data = Data()
        func append(_ text: String) { data.append(contentsOf: Array(text.utf8)) }
        func append32(_ value: Int) { withUnsafeBytes(of: UInt32(value).littleEndian) { data.append(contentsOf: $0) } }
        func append16(_ value: Int) { withUnsafeBytes(of: UInt16(value).littleEndian) { data.append(contentsOf: $0) } }
        append("RIFF"); append32(36 + bytes); append("WAVE")
        append("fmt "); append32(16); append16(1); append16(1)
        append32(sampleRate); append32(sampleRate * 2); append16(2); append16(16)
        append("data"); append32(bytes)
        data.append(Data(count: bytes))
        return data
    }

    /// Resumes the wait once, whichever comes first: the sound finishing or the timeout.
    private final class Finish: @unchecked Sendable {
        private let lock = OSAllocatedUnfairLock()
        var continuation: CheckedContinuation<Bool, Never>?

        func resume(_ silent: Bool) {
            lock.lock()
            let continuation = self.continuation
            self.continuation = nil
            lock.unlock()
            continuation?.resume(returning: silent)
        }
    }
}
