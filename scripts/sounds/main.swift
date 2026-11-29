import AVFoundation
import CoreAudio

// Renders every sound the app synthesizes to a WAV file named after it, using the app's own code,
// so a sound can be listened to, tweaked in the app's source and rendered again by its name.
// Built and run by scripts/sounds.sh (`just sounds`, `just sound NAME`); see docs/sound-and-haptics.md.
//
// Each file is at the level the app plays it on the phone's speaker, unplaced: the quiet ones are
// quiet on purpose, so files can be compared with each other as they'd be heard in a sit.

let rate = 48_000.0

struct Sound {
    let name: String
    let about: String
    let render: () -> [Float]
}

/// "softBell" as "soft-bell", "tone1k" as "tone-1k".
func kebab(_ name: String) -> String {
    var out = ""
    for (i, c) in name.enumerated() {
        let previous = i > 0 ? name[name.index(name.startIndex, offsetBy: i - 1)] : nil
        if c.isUppercase || (c.isNumber && previous?.isLetter == true) { out += "-" }
        out += c.lowercased()
    }
    return out
}

/// `seconds` of a sit as the speaker plays it: its mono mix, from the first frame.
func sit(_ plan: SessionPlan, seconds: Double, background: BackgroundSound = BackgroundSound(kind: .off),
         tones: BreathTones = BreathTones(), countBells: Bool = false, focusBells: Bool = false,
         seed: UInt64) -> [Float] {
    let voice = CueVoice(plan: plan, clock: AudioClock(sampleRate: rate), background: background,
                         tones: tones, countBells: countBells, focusBells: focusBells, backgroundSeed: seed)
    let frames = Int(seconds * rate)
    let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1)!
    let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames))!
    buffer.frameLength = AVAudioFrameCount(frames)
    // In blocks, as the audio engine pulls it.
    var done = 0
    let list = UnsafeMutableAudioBufferListPointer(buffer.mutableAudioBufferList)
    let start = list[0].mData!.assumingMemoryBound(to: Float.self)
    while done < frames {
        let block = min(4_096, frames - done)
        var one = AudioBufferList(mNumberBuffers: 1, mBuffers: AudioBuffer(
            mNumberChannels: 1, mDataByteSize: UInt32(block * 4), mData: UnsafeMutableRawPointer(start + done)))
        withUnsafeMutablePointer(to: &one) { voice.render(frameCount: block, into: UnsafeMutableAudioBufferListPointer($0)) }
        done += block
    }
    return Array(UnsafeBufferPointer(start: start, count: frames))
}

/// A 16-bit WAV the app plays through AVAudioPlayer, at the player's volume.
func wavSamples(_ data: Data, volume: Float) -> [Float] {
    data.dropFirst(44).withUnsafeBytes { raw in
        raw.bindMemory(to: Int16.self).map { Float(Int16(littleEndian: $0)) / Float(Int16.max) * volume }
    }
}

/// `sound` resampled from `from` to the files' rate, linearly: only for the 44.1 kHz players.
func resampled(_ sound: [Float], from: Double) -> [Float] {
    let count = Int(Double(sound.count) * rate / from)
    return (0..<count).map { i in
        let x = Double(i) * from / rate
        let j = Int(x)
        guard j + 1 < sound.count else { return sound[min(j, sound.count - 1)] }
        let f = Float(x - Double(j))
        return sound[j] * (1 - f) + sound[j + 1] * f
    }
}

/// Sounds laid over each other, each `at` seconds in.
func mix(_ parts: [(at: Double, sound: [Float])]) -> [Float] {
    let length = parts.map { Int($0.at * rate) + $0.sound.count }.max() ?? 0
    var out = [Float](repeating: 0, count: length)
    for part in parts {
        let offset = Int(part.at * rate)
        for (i, s) in part.sound.enumerated() { out[offset + i] += s }
    }
    return out
}

/// The last second eased to nothing, for a render cut off while it still sounds.
func fadedOut(_ sound: [Float]) -> [Float] {
    var out = sound
    let fade = min(out.count, Int(rate))
    for k in 0..<fade {
        let x = Float(k) / Float(fade)
        out[out.count - 1 - k] *= x * x
    }
    return out
}

func catalog(seed: UInt64, backgroundSeconds: Double?) -> [Sound] {
    var sounds: [Sound] = []

    // Returns.
    for sound in ReturnSound.allCases where sound.isHeard {
        sounds.append(Sound(name: "return-\(kebab(sound.rawValue))", about: "Return sound: \(sound.title)") {
            sound.samples(sampleRate: rate)
        })
    }
    sounds.append(Sound(name: "return-undo", about: "A return taken back (double tap)") {
        UndoSound.samples(sampleRate: rate)
    })

    // Minute bells.
    for bell in MinuteBell.allCases {
        sounds.append(Sound(name: "minute-\(kebab(bell.rawValue))", about: "Bell each minute: \(bell.title)") {
            bell.samples(sampleRate: rate)
        })
    }

    // The closing bell, from a one-second sit with nothing else in it.
    sounds.append(Sound(name: "closing-bell", about: "The bell that ends a sit") {
        let plan = SessionPlan(minutes: 0, pattern: nil, leadIn: 0)
        return Array(sit(plan, seconds: plan.totalDuration + 6.2, seed: seed).dropFirst(Int(plan.totalDuration * rate)))
    })

    // Natural breath's counting bells.
    let pace = Double(BreathCounting().seconds)
    for number in 1...BreathCounting.length {
        sounds.append(Sound(name: String(format: "count-bell-%02d", number),
                            about: "Counted breath \(number), at the default \(Int(pace)) s pace") {
            CountBell.strike(number: number, pace: pace, sampleRate: rate)
        })
    }
    sounds.append(Sound(name: "count-bells-sequence", about: "Counts 1 to 10 and back to 1, as a sit rings them") {
        let plan = SessionPlan(minutes: 10, pattern: nil, leadIn: 0, countSeconds: pace)
        return fadedOut(sit(plan, seconds: pace * 11 + CountBell.ringSeconds(pace: pace), countBells: true, seed: seed))
    })

    // Body scan and loving-kindness: the soft tone before each focus, or the rising bells.
    for mode in SessionMode.allCases where !mode.focuses.isEmpty {
        let count = mode.focuses.count
        let name = kebab(mode.rawValue)
        sounds.append(Sound(name: "focus-tone-\(name)", about: "\(mode.title): \(count == 1 ? "its one soft focus tone" : "the soft tone of each of its \(count) focuses, 5 s apart")") {
            // A sit gives each focus minutes: each tone is cut from a one-minute sit and laid 5 s apart.
            let plan = SessionPlan(minutes: 1, pattern: nil, focuses: count, leadIn: 0)
            let each = sit(plan, seconds: plan.focusSeconds * Double(count), seed: seed)
            let step = Int(plan.focusSeconds * rate)
            let tone = Int(CueVoice.focusCueSeconds * rate)
            return mix((0..<count).map { i in
                (at: Double(i) * 5, sound: Array(each[(i * step)..<min(each.count, i * step + min(step, tone))]))
            })
        })
        sounds.append(Sound(name: "focus-bells-\(name)", about: "\(mode.title): \(count == 1 ? "its one focus bell" : "its \(count) rising focus bells"), as Settings previews them") {
            CountBell.focusSequence(count: count, sampleRate: rate)
        })
    }

    // Breath tones: two breaths of each pacing, in each sound, at the default pitches.
    let pacings: [(String, String, BreathPattern)] = [
        ("sigh", "Cyclic sigh", .cyclicSigh(SighTiming())),
        ("box", "Box breathing", .box(BoxTiming())),
    ]
    for (key, title, pattern) in pacings {
        for sound in BreathTones.Sound.allCases {
            sounds.append(Sound(name: "breath-\(key)-\(sound.rawValue)", about: "\(title), two breaths as \(sound.title)") {
                var tones = BreathTones()
                tones.sound = sound
                let plan = SessionPlan(minutes: 10, pattern: pattern, leadIn: 0)
                return sit(plan, seconds: pattern.cycle * 2, tones: tones, seed: seed)
            })
        }
    }

    // Background sounds, at the default volume, swelling in as a sit's do.
    for kind in BackgroundSound.Kind.allCases where kind != .off {
        let seconds = backgroundSeconds ?? (kind == .bowlMeditation ? 300 : kind.isBowl ? 120 : 20)
        sounds.append(Sound(name: "background-\(kebab(kind.rawValue))",
                            about: "Background: \(kind.title), \(Int(seconds)) s at the default volume") {
            let plan = SessionPlan(minutes: 120, pattern: nil, leadIn: 0)
            return fadedOut(sit(plan, seconds: seconds, background: BackgroundSound(kind: kind), seed: seed))
        })
    }

    // The opening ripple and the summary's tune, which play through AVAudioPlayer at 44.1 kHz.
    sounds.append(Sound(name: "launch-ripple", about: "The drop and ripple as the app opens") {
        resampled(wavSamples(LaunchSound.ripple(), volume: 0.5), from: 44_100)
    })
    let notes = ReturnChime.scale.map { resampled(wavSamples(ReturnChime.note(frequency: $0), volume: 0.32), from: 44_100) }
    let home = resampled(wavSamples(ReturnChime.homeNote(), volume: 0.3), from: 44_100)
    for (i, note) in notes.enumerated() {
        sounds.append(Sound(name: String(format: "tune-note-%02d", i + 1),
                            about: "Summary tune: the note of return \(i + 1)") { note })
    }
    sounds.append(Sound(name: "tune-home", about: "Summary tune: the low C it ends on") { home })
    sounds.append(Sound(name: "tune-example", about: "Summary tune for a sit with six returns, then home") {
        let marks = [0.08, 0.2, 0.37, 0.5, 0.71, 0.86]
        let seconds = ReturnChime.tuneSeconds(returns: marks.count)
        var parts = marks.enumerated().map { (at: $1 * seconds, sound: notes[$0]) }
        parts.append((at: max(marks.last! * seconds + 0.6, seconds), sound: home))
        return mix(parts)
    })
    return sounds
}

func write(_ samples: [Float], to url: URL) throws {
    let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1)!
    let file = try AVAudioFile(forWriting: url, settings: [
        AVFormatIDKey: kAudioFormatLinearPCM, AVSampleRateKey: rate, AVNumberOfChannelsKey: 1,
        AVLinearPCMBitDepthKey: 24, AVLinearPCMIsFloatKey: false,
    ], commonFormat: .pcmFormatFloat32, interleaved: false)
    let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(max(1, samples.count)))!
    buffer.frameLength = AVAudioFrameCount(samples.count)
    samples.withUnsafeBufferPointer { buffer.floatChannelData![0].update(from: $0.baseAddress!, count: samples.count) }
    try file.write(from: buffer)
}

func decibels(_ x: Double) -> String { x > 0 ? String(format: "%6.1f dB", 20 * log10(x)) : "  silent" }

// MARK: Command line

let usage = """
Usage: render-sounds list [PATTERN...]
       render-sounds render [--out DIR] [--seed N] [--seconds N] [PATTERN...]

PATTERN is a name or a shell glob ("return-*", "*bowl*"); ".wav" is optional. None means all.
--seconds sets the length of the background sounds (default: 20 s, bowls 120 s, meditation 300 s).
--seed picks the bowls' strikes and drift (default 7, so a render is the same every time).
A file replaced by a different render is first moved to DIR/previous/, to compare the two;
a render that comes out the same leaves both as they were.
"""

var args = Array(CommandLine.arguments.dropFirst())
guard let command = args.first, ["list", "render"].contains(command) else {
    print(usage)
    exit(args.isEmpty || args.first == "-h" || args.first == "--help" ? 0 : 2)
}
args.removeFirst()
var out = URL(fileURLWithPath: "build-sounds")
var seed: UInt64 = 7
var backgroundSeconds: Double?
var patterns: [String] = []
while !args.isEmpty {
    let arg = args.removeFirst()
    switch arg {
    case "--out": out = URL(fileURLWithPath: args.removeFirst())
    case "--seed": seed = UInt64(args.removeFirst()) ?? seed
    case "--seconds": backgroundSeconds = Double(args.removeFirst())
    default: patterns.append(arg.hasSuffix(".wav") ? String(arg.dropLast(4)) : arg)
    }
}

let all = catalog(seed: seed, backgroundSeconds: backgroundSeconds)
let chosen = patterns.isEmpty ? all : all.filter { sound in patterns.contains { fnmatch($0, sound.name, 0) == 0 } }
guard !chosen.isEmpty else {
    FileHandle.standardError.write(Data("No sound matches \(patterns.joined(separator: " ")). Try: just sounds-list\n".utf8))
    exit(1)
}

if command == "list" {
    let width = chosen.map(\.name.count).max()!
    for sound in chosen { print(sound.name.padding(toLength: width + 2, withPad: " ", startingAt: 0) + sound.about) }
    exit(0)
}

let fm = FileManager.default
let previous = out.appendingPathComponent("previous")
let pathWidth = chosen.map { out.appendingPathComponent($0.name + ".wav").path.count }.max()!
try fm.createDirectory(at: previous, withIntermediateDirectories: true)
for sound in chosen {
    let url = out.appendingPathComponent(sound.name + ".wav")
    let samples = sound.render()
    // Written beside the old file first: a render that comes out the same leaves both as they
    // were, so previous/ always holds the last render that sounded different.
    let fresh = out.appendingPathComponent(".\(sound.name).new.wav")
    try? fm.removeItem(at: fresh)
    try write(samples, to: fresh)
    var unchanged = false
    if fm.fileExists(atPath: url.path) {
        if fm.contentsEqual(atPath: url.path, andPath: fresh.path) {
            unchanged = true
            try fm.removeItem(at: fresh)
        } else {
            let old = previous.appendingPathComponent(url.lastPathComponent)
            try? fm.removeItem(at: old)
            try fm.moveItem(at: url, to: old)
        }
    }
    if !unchanged { try fm.moveItem(at: fresh, to: url) }
    let peak = samples.reduce(0) { max($0, abs(Double($1))) }
    let rms = (samples.reduce(0) { $0 + Double($1) * Double($1) } / Double(max(1, samples.count))).squareRoot()
    print(url.path + String(repeating: " ", count: pathWidth - url.path.count + 2)
          + String(format: "%5.1f s  peak %@  rms %@", Double(samples.count) / rate, decibels(peak), decibels(rms))
          + (unchanged ? "  (unchanged)" : ""))
    fflush(stdout)
}
