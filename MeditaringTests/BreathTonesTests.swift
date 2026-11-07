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

    @Test func labels() {
        #expect(BreathTones.label(196) == "196 Hz")
        #expect(BreathTones.label(1_000) == "1 kHz")
    }
}
