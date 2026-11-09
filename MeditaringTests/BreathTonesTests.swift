import Foundation
import Testing
@testable import Meditaring

struct BreathTonesTests {
    @Test func savesAsStartAndEnd() {
        let tones = BreathTones(start: 40, end: 1_000)
        #expect(tones.rawValue == "40,1000")
        #expect(BreathTones(rawValue: "40,1000") == tones)
        #expect(BreathTones(rawValue: "39,500") == nil)
        #expect(BreathTones(rawValue: "100,1001") == nil)
        #expect(BreathTones(rawValue: "100") == nil)
        #expect(BreathTones(rawValue: "") == nil)
    }

    @Test func savesTheSoundOnlyWhenItIsTheShh() {
        #expect(BreathTones(start: 196, end: 294).rawValue == "196,294")
        let shh = BreathTones(start: 196, end: 294, sound: .shh)
        #expect(shh.rawValue == "196,294,shh")
        #expect(BreathTones(rawValue: "196,294,shh") == shh)
        #expect(BreathTones(rawValue: "196,294")?.sound == .wave)
        #expect(BreathTones(rawValue: "196,294,wave")?.sound == .wave)
        #expect(BreathTones(rawValue: "196,294,hum")?.sound == .hum)
        #expect(BreathTones(rawValue: "196,294,flute")?.sound == .flute)
        #expect(BreathTones(rawValue: "196,294,drum") == nil)
        #expect(BreathTones(rawValue: "196,294,") == nil)
        #expect(BreathTones(rawValue: "196,294,shh,shh") == nil)
    }

    @Test func defaultPitchesIgnoreTheSound() {
        #expect(BreathTones(start: 196, end: 294, sound: .shh).hasDefaultPitches)
        #expect(!BreathTones(start: 200, end: 294).hasDefaultPitches)
        #expect(BreathTones().sound == .shh)
        #expect(BreathTones().rawValue == "196,294,shh")
        #expect(BreathTones.Sound.allCases.first == .shh)
    }

    @Test func keepsToTheRange() {
        let tones = BreathTones(start: 10, end: 5_000)
        #expect(tones.start == 40)
        #expect(tones.end == 1_000)
    }

    @Test func breathingInGlidesFromStartToEndAndBack() {
        let tones = BreathTones(start: 100, end: 400)
        #expect(tones.frequency(.inhale, progress: 0) == 100)
        #expect(abs(tones.frequency(.inhale, progress: 0.5)! - 200) < 1e-9)
        #expect(tones.frequency(.inhale, progress: 1) == 400)
        #expect(tones.frequency(.holdIn, progress: 0.5) == 400)
        #expect(tones.frequency(.exhale, progress: 0) == 400)
        #expect(abs(tones.frequency(.exhale, progress: 1)! - 100) < 1e-9)
        #expect(tones.frequency(.holdOut, progress: 0.5) == 100)
        #expect(abs(tones.frequency(.topUp, progress: 0.5)! - 400 * pow(2, 2.0 / 12)) < 1e-9)
        #expect(tones.frequency(.open, progress: 0.5) == nil)
    }

    @Test func aFallingRangeFallsOnTheInhale() {
        let tones = BreathTones(start: 800, end: 200)
        #expect(tones.frequency(.inhale, progress: 0.5)! < 800)
        #expect(abs(tones.frequency(.exhale, progress: 1)! - 800) < 1e-9)
    }

    @Test func oneBreathPlaysTheChosenPitch() {
        let rate = 8_000.0
        let pattern = BreathPattern.box(BoxTiming(inhale: 2, holdIn: 2, exhale: 2, holdOut: 2))
        // Middle of the full hold: a steady tone at the end pitch, so count its zero crossings.
        let samples = CueVoice.oneBreath(pattern: pattern, breath: nil, level: 0,
                                         tones: BreathTones(start: 100, end: 500), sampleRate: rate)
        let hold = samples[Int(2.5 * rate)..<Int(3.5 * rate)]
        let crossings = zip(hold, hold.dropFirst()).filter { $0 < 0 && $1 >= 0 }.count
        #expect(abs(crossings - 500) <= 2)
    }

    /// The middle of a 2-second full hold in one box breath, holding steady at `end`.
    private func hold(_ sound: BreathTones.Sound, start: Int = 100, end: Int = 300,
                      rate: Double = 48_000) -> ArraySlice<Float> {
        let pattern = BreathPattern.box(BoxTiming(inhale: 2, holdIn: 2, exhale: 2, holdOut: 2))
        let samples = CueVoice.oneBreath(pattern: pattern, breath: nil, level: 0,
                                         tones: BreathTones(start: start, end: end, sound: sound), sampleRate: rate)
        return samples[Int(2.5 * rate)..<Int(3.5 * rate)]
    }

    private func rms(_ x: ArraySlice<Float>) -> Double {
        (x.reduce(0.0) { $0 + Double($1) * Double($1) } / Double(x.count)).squareRoot()
    }

    /// The RMS of `x`'s content at `hertz`, by the Goertzel algorithm.
    private func level(of x: ArraySlice<Float>, at hertz: Double, rate: Double = 48_000) -> Double {
        let coefficient = 2 * cos(2 * .pi * hertz / rate)
        var s1 = 0.0, s2 = 0.0
        for sample in x {
            (s1, s2) = (Double(sample) + coefficient * s1 - s2, s1)
        }
        let power = s1 * s1 + s2 * s2 - coefficient * s1 * s2
        return power.squareRoot() / Double(x.count) * 2.squareRoot()
    }

    @Test func everySoundPlaysAtItsLevelAgainstTheWave() {
        let wave = rms(hold(.wave))
        let levels: [BreathTones.Sound: Double] = [
            .shh: BreathTimbres.shhLevel, .hum: BreathTimbres.humLevel, .flute: BreathTimbres.fluteLevel,
        ]
        for (sound, expected) in levels {
            #expect(abs(rms(hold(sound)) / wave - expected) < 0.05, "\(sound)")
        }
    }

    @Test func theShhIsBreathNotATone() {
        // Centred three octaves above the 300 Hz hold, it crosses zero near 2.4 kHz,
        // far more often than the wave's 300 times a second.
        let shh = hold(.shh)
        let crossings = zip(shh, shh.dropFirst()).filter { $0 < 0 && $1 >= 0 }.count
        #expect(crossings > 1_800 && crossings < 3_000)
    }

    @Test func theHumAndFluteSoundTheChosenPitch() {
        for sound in [BreathTones.Sound.hum, .flute] {
            let x = hold(sound)
            let atPitch = level(of: x, at: 300)
            // Its strongest part is the pitch itself, well above a note a fifth away that it never plays.
            #expect(atPitch > 0.3 * rms(x), "\(sound)")
            #expect(atPitch > 10 * level(of: x, at: 450), "\(sound)")
        }
    }

    @Test func theHumHasHarmonicsTheWaveDoesNot() {
        #expect(level(of: hold(.hum), at: 600) > 0.1 * rms(hold(.hum)))
        #expect(level(of: hold(.wave), at: 600) < 0.01 * rms(hold(.wave)))
    }

    @Test func theNoiseComesOutAtASinesLoudnessAtAnyCentre() {
        for centre in [320.0, 2_000, 8_000] {
            var noise = BreathNoise(sampleRate: 48_000, q: BreathTimbres.shhQ, seed: 1)
            var sum = 0.0
            let count = 96_000
            for _ in 0..<count {
                let x = noise.next(centre: centre)
                sum += x * x
            }
            #expect(abs((sum / Double(count)).squareRoot() - 0.5.squareRoot()) < 0.07, "at \(centre) Hz")
        }
    }

    @Test func theHumComesOutAtASinesLoudnessFromLowToHigh() {
        for frequency in [40.0, 196, 1_000] {
            var hum = BreathHum(sampleRate: 48_000)
            var sum = 0.0
            let count = 48_000
            for _ in 0..<count {
                let x = hum.next(frequency: frequency)
                sum += x * x
            }
            #expect(abs((sum / Double(count)).squareRoot() - 0.5.squareRoot()) < 0.03, "at \(frequency) Hz")
        }
    }

    @Test func labels() {
        #expect(BreathTones.label(196) == "196 Hz")
        #expect(BreathTones.label(1_000) == "1 kHz")
    }
}
