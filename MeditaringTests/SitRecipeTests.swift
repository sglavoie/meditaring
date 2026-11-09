import Foundation
import Testing
@testable import Meditaring

/// The line that says what a sit will be, and the one note a summary keeps.
struct SitRecipeTests {
    // MARK: The recipe line

    @Test func aSighNamesItsCountsAndWhatPlaysBeneath() {
        var recipe = SitRecipe(mode: .cyclicSigh, sigh: SighTiming(inhale: 4, exhale: 8))
        recipe.background = BackgroundSound(kind: .brown)
        recipe.minuteBells = true
        #expect(recipe.line == "In 4 + 1, out 8 · brown noise · soft bell each minute")
    }

    @Test func aBoxSkipsAHoldSetToZero() {
        let recipe = SitRecipe(mode: .box, box: BoxTiming(inhale: 4, holdIn: 4, exhale: 6, holdOut: 0))
        #expect(recipe.line == "In 4, hold 4, out 6")
    }

    @Test func onlyWhatASitDoesIsNamed() {
        #expect(SitRecipe(mode: .natural).line == "\u{201C}Let it be\u{201D} midway")
        #expect(SitRecipe(mode: .natural, remindsToAllow: false).line == "Quiet until the bell")
        #expect(SitRecipe(mode: .bodyScan).line == "Each part named")
        #expect(SitRecipe(mode: .lovingKindness, speaksFocuses: false).line == "Tones, no voice")
    }

    @Test func aBackgroundThatFadesSaysForHowLong() {
        let recipe = SitRecipe(mode: .bodyScan, background: BackgroundSound(kind: .bowlMeditation, fadeAfter: 5))
        #expect(recipe.line == "Each part named · bowl meditation for 5 min")
    }

    @Test func theBreathCueIsNamedOnlyWhenItIsNotTones() {
        #expect(SitRecipe(mode: .box, breathSound: .haptics).parts.contains("breath felt as taps"))
        #expect(SitRecipe(mode: .box).parts == ["in 4, hold 4, out 4, hold 4"])
    }

    @Test func aSilentSitNamesOnlyItsCountsAndTheTaps() {
        var recipe = SitRecipe(mode: .cyclicSigh, hapticsOnly: true)
        recipe.background = BackgroundSound(kind: .pink)
        recipe.minuteBells = true
        #expect(recipe.line == "In 3 + 1, out 6 · silent, felt as taps")
    }

    // MARK: The summary's one note

    func summary(_ change: (inout SitSummary) -> Void = { _ in }) -> SitSummary {
        var summary = SitSummary(mode: .natural, minutes: 10, returns: 3, completed: true)
        change(&summary)
        return summary
    }

    @Test func aQuietSitAtTheBellSaysNothingMore() {
        #expect(summary().marginNote == nil)
    }

    @Test func whatEndedTheSitComesFirst() {
        let note = summary {
            $0.endedAtOvertimeLimit = true
            $0.pauses = [SitPause(offset: 60, seconds: 30, cause: .you)]
            $0.returns = 0
        }.marginNote
        #expect(note?.hasPrefix("Sat 60 minutes past the bell") == true)
    }

    @Test func aSitTooShortToKeepSaysSoBeforeItsPauses() {
        let note = summary {
            $0.saved = false
            $0.pauses = [SitPause(offset: 5, seconds: 30, cause: .you)]
        }.marginNote
        #expect(note == "Too short to keep, so no ring grew.")
    }

    @Test func pausesComeBeforeTheBreathAndTheFirstReturnHint() {
        let note = summary {
            $0.mode = .cyclicSigh
            $0.returns = 0
            $0.pauses = [SitPause(offset: 60, seconds: 30, cause: .you)]
        }.marginNote
        #expect(note == "Paused once for 30 sec")
    }

    @Test func aPacedSitAtTheBellLetsTheBreathGo() {
        #expect(summary { $0.mode = .box; $0.returns = 0 }.marginNote == "Let your breath find its own pace again.")
        #expect(summary { $0.returns = 0 }.marginNote == "Next time, a tap marks each drift you notice.")
    }
}
