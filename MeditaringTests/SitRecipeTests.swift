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
        #expect(SitRecipe(mode: .bodyScan).line == "Rising bells, 10 parts")
        #expect(SitRecipe(mode: .bodyScan, focusParts: 4).line == "Rising bells, 4 parts")
        #expect(SitRecipe(mode: .bodyScan, focusCue: .voice, focusParts: 4).line == "Each part named")
        #expect(SitRecipe(mode: .lovingKindness).line == "Rising bells")
        #expect(SitRecipe(mode: .lovingKindness, focusCue: .voice).line == "Each person named")
        // Open awareness keeps its own switch; a cue set for it changes nothing.
        #expect(SitRecipe(mode: .openAwareness, speaksFocuses: false, focusCue: .voice, remindsToAllow: false).line == "Quiet until the bell")
    }

    @Test func aLineStartsWithACapitalEvenAfterAnOpeningQuote() {
        #expect("the feet".capitalizedFirst == "The feet")
        #expect("\u{201C}let it be\u{201D} midway".capitalizedFirst == "\u{201C}Let it be\u{201D} midway")
        #expect("in 3 + 1, out 6".capitalizedFirst == "In 3 + 1, out 6")
        #expect("".capitalizedFirst == "")
    }

    @Test func aBackgroundThatFadesSaysForHowLong() {
        let recipe = SitRecipe(mode: .bodyScan, focusCue: .voice, background: BackgroundSound(kind: .bowlMeditation, fadeAfter: 5))
        #expect(recipe.line == "Each part named · bowl meditation for 5 min")
    }

    @Test func theBreathCueIsNamedOnlyWhenItIsNotTones() {
        #expect(SitRecipe(mode: .box, breathSound: .haptics).parts.contains("breath felt as taps"))
        #expect(SitRecipe(mode: .box).parts == ["in 4, hold 4, out 4, hold 4"])
    }

    @Test func musicIsNamedBesideTheBackgroundSound() {
        let recipe = SitRecipe(mode: .box, background: BackgroundSound(kind: .brown), music: SitMusic(file: "Rain.mp3"))
        #expect(recipe.parts.suffix(2) == ["brown noise", "your music"])
    }

    @Test func aSilentSitNamesOnlyItsCountsAndTheTaps() {
        var recipe = SitRecipe(mode: .cyclicSigh, hapticsOnly: true)
        recipe.background = BackgroundSound(kind: .pink)
        recipe.music = SitMusic(file: "Rain.mp3")
        recipe.minuteBells = true
        #expect(recipe.line == "In 3 + 1, out 6 · silent, felt as taps")
    }

    // MARK: The one thing beside a summary's ring

    func summary(_ change: (inout SitSummary) -> Void = { _ in }) -> SitSummary {
        var summary = SitSummary(mode: .natural, minutes: 10, returns: 3, completed: true)
        change(&summary)
        return summary
    }

    @Test func aQuietSitAtTheBellSaysNothingMore() {
        #expect(summary().aside(milestone: nil) == nil)
    }

    @Test func whatEndedTheSitComesFirst() {
        let aside = summary {
            $0.endedAtOvertimeLimit = true
            $0.pauses = [SitPause(offset: 60, seconds: 30, cause: .you)]
            $0.returns = 0
            $0.asksMood = true
        }.aside(milestone: "100 sits")
        guard case .ending(let note) = aside else { Issue.record("Expected the ending, got \(String(describing: aside))"); return }
        #expect(note.hasPrefix("Sat 60 minutes past the bell"))
    }

    @Test func aSitTooShortToKeepSaysSoBeforeItsPauses() {
        let aside = summary {
            $0.saved = false
            $0.pauses = [SitPause(offset: 5, seconds: 30, cause: .you)]
        }.aside(milestone: nil)
        #expect(aside == .ending("Too short to keep, so no ring grew."))
    }

    @Test func howYouFeelComesBeforeAMilestone() {
        // The check-in said it would ask again after the sit, so a milestone can't take its place.
        let aside = summary { $0.asksMood = true }.aside(milestone: "A hundred sits. A knot has formed in the wood.")
        #expect(aside == .mood)
    }

    @Test func aMilestoneShowsWhenNoRatingIsAsked() {
        let aside = summary().aside(milestone: "A hundred sits. A knot has formed in the wood.")
        #expect(aside == .milestone("A hundred sits. A knot has formed in the wood."))
    }

    @Test func howYouFeelComesBeforeAQuietNote() {
        let aside = summary {
            $0.asksMood = true
            $0.pauses = [SitPause(offset: 60, seconds: 30, cause: .you)]
        }.aside(milestone: nil)
        #expect(aside == .mood)
    }

    @Test func pausesComeBeforeTheFirstReturnHint() {
        let aside = summary {
            $0.mode = .cyclicSigh
            $0.returns = 0
            $0.pauses = [SitPause(offset: 60, seconds: 30, cause: .you)]
        }.aside(milestone: nil)
        #expect(aside == .note("Paused once for 30 sec"))
    }

    @Test func aPacedSitNeedsNoWordAboutLettingTheBreathGo() {
        #expect(summary { $0.mode = .box }.aside(milestone: nil) == nil)
        #expect(summary { $0.returns = 0 }.aside(milestone: nil) == .note("Next time, a tap marks each drift you notice."))
    }
}
