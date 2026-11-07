import Foundation
import Testing
@testable import Meditaring

struct SilentSwitchTests {
    @Test func aProbeThatEndsAtOnceWasSilenced() {
        #expect(SilentSwitch.isSilenced(elapsed: 0.01))
        #expect(!SilentSwitch.isSilenced(elapsed: SilentSwitch.probeSeconds))
    }

    @Test func theProbeIsAWavOfSilence() {
        let data = SilentSwitch.wav(seconds: 0.3)
        let samples = 13_230
        #expect(data.count == 44 + samples * 2)
        #expect(String(decoding: data.prefix(4), as: UTF8.self) == "RIFF")
        #expect(String(decoding: data[8..<16], as: UTF8.self) == "WAVEfmt ")
        #expect(data.dropFirst(44).allSatisfy { $0 == 0 })
    }
}

@MainActor
struct SilentSwitchProbeTests {
    /// The probe's completion arrives off the main thread; checking must not trap on it.
    @Test func checkingTheSwitchReturns() async {
        _ = await SilentSwitch.probeIsSilenced()
    }
}
