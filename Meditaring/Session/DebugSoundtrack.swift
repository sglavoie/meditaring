import AVFoundation

/// Keeps a copy of everything the app plays, for the App Store preview video
/// (`scripts/app-store-preview.sh`): a simulator's sound can't be recorded from outside, and the
/// app plays through more than one engine (the sit's own render, and players for the opening
/// ripple, the summary's tune and the voice). Debug builds started with
/// `MEDITARING_DEBUG_SOUNDTRACK=1` write each sound into `tmp/soundtrack/` in the app's container,
/// with the wall-clock time it started, in `events.jsonl`, one JSON object a line:
///
/// - `{"kind":"stream","file":"stream-1.f32","rate":48000,"channels":1,"start":…}`: a sit's
///   render, as raw 32-bit float samples from its first frame on.
/// - `{"kind":"clip","file":"clip-2.wav","start":…,"volume":0.32,"voice":"…"}`: a player started,
///   at the volume it would have played at; a later clip of the same `voice` cuts the one before,
///   as restarting a player does.
/// - `{"kind":"mark","name":"summary","start":…}`: a moment the preview's cuts can be timed from,
///   where the app's own timing varies from take to take (the summary coming up after the bell).
///
/// It pairs with `MEDITARING_DEBUG_MUTE`, so the Mac capturing the preview stays quiet while the
/// app still writes what it would have played. Release builds keep nothing.
enum DebugSoundtrack {
    #if DEBUG
    static let enabled = ProcessInfo.processInfo.environment["MEDITARING_DEBUG_SOUNDTRACK"] != nil

    private static let queue = DispatchQueue(label: "debug-soundtrack")
    nonisolated(unsafe) private static var count = 0

    private static let folder: URL = {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("soundtrack", isDirectory: true)
        if enabled {
            try? FileManager.default.removeItem(at: url)
            try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        }
        return url
    }()

    /// The next file's name, numbered in the order sounds began.
    private static func name(_ prefix: String, _ ext: String) -> String {
        count += 1
        return "\(prefix)-\(count).\(ext)"
    }

    private static func log(_ event: [String: Any]) {
        guard let line = try? JSONSerialization.data(withJSONObject: event, options: [.sortedKeys]) else { return }
        let url = folder.appendingPathComponent("events.jsonl")
        if let handle = try? FileHandle(forWritingTo: url) {
            handle.seekToEndOfFile()
            handle.write(line + Data([0x0A]))
            try? handle.close()
        } else {
            try? (line + Data([0x0A])).write(to: url)
        }
    }

    /// One render's file, opened on its first buffer; only ever touched on `queue`.
    private final class Stream: @unchecked Sendable {
        var handle: FileHandle?
    }

    /// The wall-clock time of an audio host time, both counted from the same boot clock.
    private static func wallClock(hostTime: UInt64) -> Double {
        let host = AVAudioTime.seconds(forHostTime: hostTime)
        return Date().timeIntervalSince1970 - (ProcessInfo.processInfo.systemUptime - host)
    }
    #endif

    /// Keeps what `node` renders, from its first frame, for as long as its engine runs.
    static func record(_ node: AVAudioNode) {
        #if DEBUG
        guard enabled else { return }
        let format = node.outputFormat(forBus: 0)
        let stream = Stream()
        node.installTap(onBus: 0, bufferSize: 4096, format: format) { buffer, when in
            guard let channels = buffer.floatChannelData else { return }
            let frames = Int(buffer.frameLength)
            let channelCount = Int(format.channelCount)
            // Interleaved, as ffmpeg reads raw samples.
            var samples = [Float](repeating: 0, count: frames * channelCount)
            for frame in 0..<frames {
                for channel in 0..<channelCount {
                    samples[frame * channelCount + channel] = channels[channel][frame]
                }
            }
            let data = samples.withUnsafeBytes { Data($0) }
            let start = when.isHostTimeValid ? wallClock(hostTime: when.hostTime) : Date().timeIntervalSince1970
            queue.async {
                if stream.handle == nil {
                    let file = name("stream", "f32")
                    let url = folder.appendingPathComponent(file)
                    FileManager.default.createFile(atPath: url.path, contents: nil)
                    stream.handle = try? FileHandle(forWritingTo: url)
                    log(["kind": "stream", "file": file, "rate": format.sampleRate,
                         "channels": channelCount, "start": start])
                }
                stream.handle?.write(data)
            }
        }
        #endif
    }

    /// Notes that something worth timing a cut from has just happened.
    static func mark(_ name: String) {
        #if DEBUG
        guard enabled else { return }
        let start = Date().timeIntervalSince1970
        queue.async { log(["kind": "mark", "name": name, "start": start]) }
        #endif
    }

    /// Notes that `player` has just started, at the `volume` it plays at when not muted.
    @MainActor
    static func played(_ player: AVAudioPlayer, volume: Float) {
        #if DEBUG
        guard enabled else { return }
        let start = Date().timeIntervalSince1970
        let voice = String(UInt(bitPattern: ObjectIdentifier(player).hashValue), radix: 16)
        let data = player.data
        let source = player.url
        queue.async {
            let file: String
            if let data {
                file = name("clip", "wav")
                try? data.write(to: folder.appendingPathComponent(file))
            } else if let source {
                file = name("clip", source.pathExtension)
                try? FileManager.default.copyItem(at: source, to: folder.appendingPathComponent(file))
            } else {
                return
            }
            log(["kind": "clip", "file": file, "start": start, "volume": volume, "voice": voice])
        }
        #endif
    }
}
