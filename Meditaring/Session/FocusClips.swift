import AVFoundation

/// The recorded names of a practice's focuses, decoded once at the start of a sit into plain
/// samples at the engine's rate, so the render thread can mix them in without touching a file.
/// A focus without a recording is nil, and the live synthesized voice stands in for it.
struct FocusClips: Sendable {
    /// One per focus, in order.
    let clips: [[Float]?]

    static let none = FocusClips(clips: [])

    init(clips: [[Float]?]) {
        self.clips = clips
    }

    /// One recording per focus, from whichever sets `VoiceSets` chose; nil where there is none.
    init(urls: [URL?], sampleRate: Double) {
        clips = urls.map { $0.flatMap { Self.decode($0, sampleRate: sampleRate) } }
    }

    static let fileExtension = "m4a"

    func clip(for focus: Int) -> [Float]? {
        clips.indices.contains(focus) ? clips[focus] : nil
    }

    /// Whether every focus has its own recording, so the synthesized voice is never needed.
    var isComplete: Bool { !clips.isEmpty && clips.allSatisfy { $0 != nil } }

    /// Mono samples at `sampleRate`, whatever the file's own rate and channels.
    static func decode(_ url: URL, sampleRate: Double) -> [Float]? {
        guard let file = try? AVAudioFile(forReading: url),
              let target = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1),
              let converter = AVAudioConverter(from: file.processingFormat, to: target),
              let input = AVAudioPCMBuffer(pcmFormat: file.processingFormat,
                                           frameCapacity: AVAudioFrameCount(file.length)),
              (try? file.read(into: input)) != nil
        else { return nil }
        let ratio = sampleRate / file.processingFormat.sampleRate
        let capacity = AVAudioFrameCount(Double(input.frameLength) * ratio) + 1024
        guard let output = AVAudioPCMBuffer(pcmFormat: target, frameCapacity: capacity) else { return nil }
        // Downmixing to mono averages the channels instead of dropping all but the first.
        converter.downmix = true
        var consumed = false
        var error: NSError?
        let status = converter.convert(to: output, error: &error) { _, inputStatus in
            if consumed {
                inputStatus.pointee = .endOfStream
                return nil
            }
            consumed = true
            inputStatus.pointee = .haveData
            return input
        }
        guard status != .error, let data = output.floatChannelData else { return nil }
        return Array(UnsafeBufferPointer(start: data[0], count: Int(output.frameLength)))
    }
}
