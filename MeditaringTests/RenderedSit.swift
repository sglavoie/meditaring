import AVFoundation
@testable import Meditaring

/// A span of a sit rendered offline, the way the audio engine would pull it, and what can be
/// measured in it: how loud it got, how loud each stretch was, and when a sound began.
struct RenderedSit {
    /// The mono mix, one sample per frame.
    let samples: [Float]
    let sampleRate: Double
    /// Sit time, in seconds, of the first sample.
    let start: Double

    /// Renders `seconds` of `voice` from wherever its clock stands, in one call.
    init(_ voice: CueVoice, clock: AudioClock, seconds: Double) {
        self.init(voice, clock: clock, frames: Int((seconds * clock.sampleRate).rounded()))
    }

    /// Renders `frames` of `voice` from wherever its clock stands, in one call.
    init(_ voice: CueVoice, clock: AudioClock, frames: Int) {
        sampleRate = clock.sampleRate
        start = clock.elapsed
        samples = Self.mono(voice, frames: frames, sampleRate: clock.sampleRate)
    }

    init(samples: [Float], sampleRate: Double, start: Double) {
        self.samples = samples
        self.sampleRate = sampleRate
        self.start = start
    }

    /// Renders `frames` of `voice`'s mono mix in one call.
    static func mono(_ voice: CueVoice, frames: Int, sampleRate: Double) -> [Float] {
        guard frames > 0 else { return [] }
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames))!
        buffer.frameLength = AVAudioFrameCount(frames)
        voice.render(frameCount: frames, into: UnsafeMutableAudioBufferListPointer(buffer.mutableAudioBufferList))
        return Array(UnsafeBufferPointer(start: buffer.floatChannelData![0], count: frames))
    }

    /// Renders `frames` of `voice` split into its parts, one array per `SitStem`, in order.
    static func stems(_ voice: CueVoice, frames: Int) -> [[Float]] {
        let buffers = SitStem.allCases.map { _ in UnsafeMutablePointer<Float>.allocate(capacity: frames) }
        defer { buffers.forEach { $0.deallocate() } }
        voice.render(frameCount: frames, stems: buffers)
        return buffers.map { Array(UnsafeBufferPointer(start: $0, count: frames)) }
    }

    /// A sit and its clock, joined `startAt` seconds in, at 48 kHz unless told otherwise.
    static func voice(_ plan: SessionPlan, startAt: Double, sampleRate: Double = 48_000,
                      background: BackgroundSound = BackgroundSound(kind: .off),
                      audible: Bool = true) -> (CueVoice, AudioClock) {
        let clock = AudioClock(sampleRate: sampleRate)
        let voice = CueVoice(plan: plan, clock: clock, background: background, audible: audible,
                             startAt: startAt, backgroundSeed: 7)
        return (voice, clock)
    }

    /// Sit time, in seconds, just past the last sample.
    var end: Double { start + Double(samples.count) / sampleRate }

    /// Where sit time `t` falls in `samples`, kept within them.
    func index(_ t: Double) -> Int {
        min(samples.count, max(0, Int(((t - start) * sampleRate).rounded())))
    }

    /// The samples between sit times `from` and `to`.
    func span(from: Double? = nil, to: Double? = nil) -> ArraySlice<Float> {
        samples[index(from ?? start)..<index(to ?? end)]
    }

    /// The loudest sample, in absolute value, between `from` and `to` (the whole render by default).
    func peak(from: Double? = nil, to: Double? = nil) -> Float {
        span(from: from, to: to).map(abs).max() ?? 0
    }

    /// The root mean square level between `from` and `to`.
    func rms(from: Double? = nil, to: Double? = nil) -> Double {
        let span = span(from: from, to: to)
        guard !span.isEmpty else { return 0 }
        return (span.reduce(0) { $0 + Double($1) * Double($1) } / Double(span.count)).squareRoot()
    }

    /// The level of each consecutive `window` seconds, from the start of the render.
    func rms(window: Double) -> [Double] {
        stride(from: start, to: end - window / 2, by: window).map { rms(from: $0, to: min(end, $0 + window)) }
    }

    /// Sit time of the first sample past `after` louder than `threshold`; nil when none is.
    func onset(after: Double? = nil, threshold: Float = 1e-5) -> Double? {
        let from = index(after ?? start)
        guard let i = samples[from...].firstIndex(where: { abs($0) > threshold }) else { return nil }
        return start + Double(i) / sampleRate
    }

    /// The largest jump between neighbouring samples: a click shows up as one far bigger than the
    /// sound's own steepest slope.
    var largestStep: Float {
        zip(samples, samples.dropFirst()).map { abs($1 - $0) }.max() ?? 0
    }
}
