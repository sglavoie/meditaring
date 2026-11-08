import Foundation
import Testing
@testable import Meditaring

struct SitCuesTests {
    @Test func defaultsToSoundAndHaptics() {
        let defaults = UserDefaults(suiteName: "SitCuesTests.\(UUID().uuidString)")!
        #expect(SitCues.saved(defaults: defaults) == .soundAndHaptics)
    }

    @Test func readsEachChoiceFromItsSwitches() {
        let defaults = UserDefaults(suiteName: "SitCuesTests.\(UUID().uuidString)")!
        defaults.set(true, forKey: SitCues.soundOnlyKey)
        #expect(SitCues.saved(defaults: defaults) == .soundOnly)
        defaults.set(true, forKey: SitCues.hapticsOnlyKey)
        // Haptics only wins if both were ever set, as it did before there was a third choice.
        #expect(SitCues.saved(defaults: defaults) == .hapticsOnly)
    }

    @Test func eachChoiceSetsAtMostOneSwitch() {
        for cues in SitCues.allCases {
            #expect(!(cues.isHapticsOnly && cues.isSoundOnly))
            #expect(SitCues(hapticsOnly: cues.isHapticsOnly, soundOnly: cues.isSoundOnly) == cues)
        }
    }
}
