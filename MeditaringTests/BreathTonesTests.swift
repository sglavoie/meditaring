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
        #expect(BreathTones(rawValue: "196,294,hum") == nil)
        #expect(BreathTones(rawValue: "196,294,") == nil)
        #expect(BreathTones(rawValue: "196,294,shh,shh") == nil)
    }

    @Test func defaultPitchesIgnoreTheSound() {
        #expect(BreathTones(start: 196, end: 294, sound: .shh).hasDefaultPitches)
        #expect(!BreathTones(start: 200, end: 294).hasDefaultPitches)
        #expect(BreathTones().sound == .wave)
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

    @Test func theShhIsADelicateBreathAtTheChosenPitchesBand() {
        let rate = 48_000.0
        let pattern = BreathPattern.box(BoxTiming(inhale: 2, holdIn: 2, exhale: 2, holdOut: 2))
        func hold(_ sound: BreathTones.Sound) -> ArraySlice<Float> {
            let samples = CueVoice.oneBreath(pattern: pattern, breath: nil, level: 0,
                                             tones: BreathTones(start: 100, end: 300, sound: sound), sampleRate: rate)
            return samples[Int(2.5 * rate)..<Int(3.5 * rate)]
        }
        func rms(_ x: ArraySlice<Float>) -> Double {
            (x.reduce(0.0) { $0 + Double($1) * Double($1) } / Double(x.count)).squareRoot()
        }
        let wave = hold(.wave), shh = hold(.shh)
        // As loud as the wave, brought down to its delicate level.
        #expect(abs(rms(shh) / rms(wave) - CueVoice.shhLevel) < 0.05)
        // Noise, not a tone: centred three octaves above the 300 Hz hold, it crosses zero
        // near 2.4 kHz, far more often than the wave's 300 times a second.
        let crossings = zip(shh, shh.dropFirst()).filter { $0 < 0 && $1 >= 0 }.count
        #expect(crossings > 1_800 && crossings < 3_000)
    }

    @Test func theShhComesOutAtASinesLoudnessAtAnyCentre() {
        for centre in [320.0, 2_000, 8_000] {
            var shh = BreathShh(sampleRate: 48_000)
            var sum = 0.0
            let count = 96_000
            for _ in 0..<count {
                let x = shh.next(centre: centre)
                sum += x * x
            }
            #expect(abs((sum / Double(count)).squareRoot() - 0.5.squareRoot()) < 0.07, "at \(centre) Hz")
        }
    }

    @Test func labels() {
        #expect(BreathTones.label(196) == "196 Hz")
        #expect(BreathTones.label(1_000) == "1 kHz")
    }
}
