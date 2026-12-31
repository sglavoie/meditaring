import Foundation
import Testing
@testable import Meditaring

/// The mark on a changed setting, and **Reset this practice**.
@MainActor
struct SettingChangesTests {
    let defaults = UserDefaults(suiteName: "SettingChangesTests.\(UUID().uuidString)")!
    var changes: SettingChanges { SettingChanges(defaults: defaults) }

    @Test func aNewInstallHasNothingChanged() {
        #expect(!changes.why && !changes.practices && !changes.sitLengths && !changes.soundHaptics)
        #expect(!changes.reminder && !changes.fineTuning && !changes.yourSits)
        for mode in SessionMode.allCases { #expect(!changes.practice(mode), "\(mode)") }
    }

    @Test func aDefaultWrittenOutIsNotAChange() {
        defaults.set(true, forKey: SessionController.faceDownSilencesKey)
        defaults.set(SitTextBrightness.defaultLevel, forKey: SitTextBrightness.levelKey)
        defaults.set(BoxTiming().rawValue, forKey: BoxTiming.storageKey)
        defaults.set(BreathTones().rawValue, forKey: BreathTones.storageKey)
        defaults.set(ReturnSound.standard.rawValue, forKey: ReturnSound.storageKey)
        defaults.set(false, forKey: SessionController.minuteBellKey(.box))
        #expect(!changes.fineTuning && !changes.soundHaptics && !changes.practice(.box))
    }

    @Test func eachSettingsRowSeesItsPage() {
        defaults.set(true, forKey: SitCues.hapticsOnlyKey)
        #expect(changes.soundHaptics)
        defaults.set(false, forKey: LaunchSound.key)
        #expect(changes.launchSound && changes.fineTuning)
        defaults.set(true, forKey: HealthSync.mindfulKey)
        #expect(changes.yourSits)
        defaults.set(false, forKey: Why.showsKey)
        #expect(changes.why)
        var lengths = SitLengths()
        lengths[0] = 4
        defaults.set(lengths.rawValue, forKey: SitLengths.storageKey)
        #expect(changes.sitLengths)
    }

    /// A setting shown only under another counts only while it shows.
    @Test func aHiddenSettingIsNoChange() {
        defaults.set(0.5, forKey: SitTextBrightness.levelKey)
        #expect(changes.dimLevel)
        defaults.set(false, forKey: SitTextBrightness.dimKey)
        #expect(!changes.dimLevel && changes.dims)

        defaults.set(true, forKey: SpatialSound.followsHeadKey)
        #expect(changes.keepsSoundsStill)
        defaults.set(false, forKey: SpatialSound.key)
        #expect(!changes.keepsSoundsStill && changes.placesSounds)

        defaults.set(true, forKey: HealthSync.stateOfMindKey)
        #expect(!changes.stateOfMind)
        defaults.set(true, forKey: Mood.ratingsKey)
        #expect(changes.stateOfMind)
    }

    @Test func aPracticeHidesWhatItsSwitchesTurnOff() {
        defaults.set(BackgroundSound(kind: .off, volume: 0.9, fadeAfter: 5).rawValue, forKey: BackgroundSound.storageKey(.natural))
        defaults.set(MinuteBell.allCases.last!.rawValue, forKey: MinuteBell.storageKey(.natural))
        defaults.set(BreathCounting(isOn: false, seconds: 9, bells: false).rawValue, forKey: BreathCounting.storageKey)
        #expect(!changes.practice(.natural))
        defaults.set(0.3, forKey: SessionController.voiceVolumeKey(.natural))
        #expect(changes.voice(.natural))
        defaults.set(false, forKey: SessionController.remindsToAllowKey(.natural))
        // The volume no longer counts once the voice says nothing, but the switch turned off does.
        #expect(changes.voice(.natural))

        defaults.set(7, forKey: FocusParts.storageKey)
        #expect(changes.cues(.bodyScan))
        defaults.set(FocusCue.voice.rawValue, forKey: FocusCue.storageKey(.bodyScan))
        #expect(changes.cues(.bodyScan))
        #expect(!changes.cues(.lovingKindness))
    }

    @Test func aPracticesOwnSettingsMarkItAlone() {
        defaults.set(true, forKey: SessionController.minuteBellKey(.box))
        #expect(changes.practice(.box))
        #expect(!changes.practice(.cyclicSigh))
        defaults.set(SighTiming(inhale: 4, exhale: 8).rawValue, forKey: SighTiming.storageKey)
        #expect(changes.practice(.cyclicSigh) && !changes.practice(.natural))
        defaults.set(BreathSound.haptics.rawValue, forKey: BreathSound.storageKey(.natural))
        #expect(!changes.practice(.natural), "Natural breath has no breath cue")
    }

    /// The keys keep the names they've always had, so nobody's choices move with the update.
    @Test func resetRemovesThePracticesOwnKeys() {
        #expect(Set(SettingChanges.practiceKeys(.box)) == [
            "focusCue.box", "speaksFocuses.box", "remindsToAllow.box", "voiceVolume.box",
            "breathSound.box", "breathVolume.box", "backgroundSound.box", "music.box", "minuteBell.box",
            "minuteBellSound.box", "guidedStart.box", "boxTiming",
        ])
        #expect(SettingChanges.practiceKeys(.natural).contains("breathCounting"))
        #expect(SettingChanges.practiceKeys(.bodyScan).contains("bodyScanParts"))
        #expect(SettingChanges.practiceKeys(.cyclicSigh).contains("sighTiming"))
        for mode in SessionMode.allCases {
            #expect(!SettingChanges.practiceKeys(mode).contains(BreathTones.storageKey))
            // Every key it removes syncs, so the reset reaches every phone; the music's files stay on each.
            #expect(Set(SettingChanges.practiceKeys(mode)).subtracting([SitMusic.storageKey(mode)]).isSubset(of: SettingsSync.syncedKeys), "\(mode)")
        }
    }

    @Test func ownWordsShowOnlyWhereOneLineHoldsAndResetClearsThem() {
        for mode in SessionMode.allCases { defaults.set("  just this\nbreath ", forKey: SitWords.storageKey(mode)) }
        for mode in SessionMode.allCases {
            let takesWords = mode == .natural || mode == .openAwareness
            #expect(SitWords.saved(mode, defaults: defaults) == (takesWords ? "just this breath" : nil), "\(mode)")
            #expect(changes.practice(mode) == takesWords, "\(mode)")
        }
        defaults.set(" ", forKey: SitWords.storageKey(.openAwareness))
        #expect(SitWords.saved(.openAwareness, defaults: defaults) == nil && !changes.practice(.openAwareness))
        changes.resetPractice(.natural)
        #expect(SitWords.saved(.natural, defaults: defaults) == nil && !changes.practice(.natural))
    }

    @Test func resetPutsOnePracticeBackAndLeavesTheRest() {
        var tones = BreathTones()
        tones.sound = .flute
        defaults.set(tones.rawValue, forKey: BreathTones.storageKey)
        defaults.set(BoxTiming(inhale: 5, holdIn: 0, exhale: 5, holdOut: 0).rawValue, forKey: BoxTiming.storageKey)
        defaults.set(BreathSound.haptics.rawValue, forKey: BreathSound.storageKey(.box))
        defaults.set(BackgroundSound(kind: .pink).rawValue, forKey: BackgroundSound.storageKey(.box))
        defaults.set(true, forKey: SessionController.minuteBellKey(.box))
        defaults.set(BackgroundSound(kind: .brown).rawValue, forKey: BackgroundSound.storageKey(.natural))
        defaults.set(SighTiming(inhale: 4, exhale: 8).rawValue, forKey: SighTiming.storageKey)
        defaults.set(2, forKey: LengthChoice.storageKey(SessionMode.box.rawValue))
        #expect(changes.practice(.box))

        changes.resetPractice(.box)

        #expect(!changes.practice(.box))
        let box = SitRecipe.saved(.box, defaults: defaults)
        #expect(box.box == BoxTiming() && box.breathSound == .tones && box.background == BackgroundSound() && !box.minuteBells)
        #expect(changes.breathTones, "the tones are shared, so they stay")
        #expect(changes.practice(.natural) && changes.practice(.cyclicSigh))
        #expect(defaults.integer(forKey: LengthChoice.storageKey(SessionMode.box.rawValue)) == 2)
    }
}
