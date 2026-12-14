import Foundation
import Testing
@testable import Meditaring

/// A guided start: the paced breath guides only the first minutes, fades away by then over the
/// usual release, and the rest of the sit is unpaced to the bell, as one sit.
struct GuidedStartTests {
    static func plan(minutes: Int?, guide: Int?, pattern: BreathPattern = .cyclicSigh(),
                     minuteBells: Bool = false) -> SessionPlan {
        SessionPlan(minutes: minutes, pattern: pattern, minuteBells: minuteBells,
                    guideSeconds: guide.map { Double($0 * 60) })
    }

    // MARK: The plan

    @Test func theWholeSitIsGuidedAsBefore() {
        #expect(GuidedStart().minutes == nil)
        #expect(Self.plan(minutes: 10, guide: nil) == SessionPlan(minutes: 10, pattern: .cyclicSigh()))
        let plan = Self.plan(minutes: 10, guide: nil)
        #expect(plan.guidanceEnd == plan.guidedEnd)
        #expect(plan.releaseDuration == SessionPlan.releaseSeconds)
        #expect(plan.guidedCycles == plan.cycles)
        #expect(plan.moment(at: plan.totalDuration - 1).phase.isBreathStep)
    }

    @Test func eachChoiceEndsTheGuidanceByItsMinute() {
        let choices: [(GuidedStart, Int, Double)] = [
            (GuidedStart(.one), 1, 15), (GuidedStart(.three), 3, 45), (GuidedStart(.five), 5, 75),
            (GuidedStart(.custom, custom: 8), 8, 75),
        ]
        for (guided, minutes, release) in choices {
            #expect(guided.minutes == minutes)
            let plan = Self.plan(minutes: 20, guide: guided.minutes)
            #expect(plan.guidanceEnd == plan.leadIn + Double(minutes * 60))
            // Up to 75 seconds, or a quarter of the guidance, inside it.
            #expect(plan.releaseDuration == release)
            #expect(plan.breathCue(at: plan.guidanceEnd - release - 0.01) == 1)
            #expect(plan.breathCue(at: plan.guidanceEnd) == 0)
            // Same length, same sit.
            #expect(plan.totalDuration == Self.plan(minutes: 20, guide: nil).totalDuration)
        }
    }

    @Test func theCueFadesSmoothlyThenStaysOff() {
        let plan = Self.plan(minutes: 20, guide: 3)
        var last = 1.0
        for t in stride(from: plan.guidanceEnd - plan.releaseDuration, through: plan.guidanceEnd, by: 0.5) {
            let cue = plan.breathCue(at: t)
            #expect(cue <= last)
            #expect(last - cue < 0.02)
            last = cue
        }
        for t in stride(from: plan.guidanceEnd, to: plan.totalDuration + 30, by: 7) {
            #expect(plan.breathCue(at: t) == 0)
            let moment = plan.moment(at: t)
            #expect(!moment.phase.isBreathStep)
            // No words for the breath, no light, no taps: an unpaced sit, then its bell.
            #expect(BreathLight.level(moment, topsUp: true) == 0)
            #expect(SessionHaptics.taps(moment.phase).isEmpty)
        }
        #expect(plan.moment(at: plan.guidanceEnd + 1).phase == .open)
        #expect(plan.moment(at: plan.totalDuration).phase == .finished)
    }

    @Test func aSitNoLongerThanTheGuidanceIsGuidedThroughout() {
        for (minutes, guide) in [(3, 3), (2, 5), (1, 3)] {
            let plan = Self.plan(minutes: minutes, guide: guide)
            #expect(plan == SessionPlan(minutes: minutes, pattern: .cyclicSigh()))
            #expect(plan.guideSeconds == nil)
        }
        // A minute longer is a guided start.
        #expect(Self.plan(minutes: 4, guide: 3).guideSeconds == 180)
    }

    @Test func anOpenEndedSitCanStartGuidedOrBeGuidedThroughout() {
        let guided = Self.plan(minutes: nil, guide: 5)
        #expect(guided.releaseDuration == SessionPlan.releaseSeconds)
        #expect(guided.breathCue(at: guided.guidanceEnd - SessionPlan.releaseSeconds - 1) == 1)
        #expect(guided.breathCue(at: guided.guidanceEnd + 600) == 0)
        #expect(guided.moment(at: guided.leadIn + 3600).phase == .open)
        let throughout = Self.plan(minutes: nil, guide: nil)
        #expect(throughout.releaseDuration == 0)
        #expect(throughout.breathCue(at: throughout.totalDuration - 1) == 1)
    }

    @Test func boxBreathingHasOneToo() {
        let plan = Self.plan(minutes: 10, guide: 1, pattern: .box(BoxTiming()))
        #expect(plan.breathCue(at: plan.guidanceEnd) == 0)
        #expect(plan.moment(at: plan.guidanceEnd).phase == .open)
    }

    @Test func otherPracticesIgnoreIt() {
        let counted = SessionPlan(minutes: 10, pattern: nil, countSeconds: 6, guideSeconds: 60)
        #expect(counted == SessionPlan(minutes: 10, pattern: nil, countSeconds: 6))
        let closing = SessionPlan(minutes: 10, pattern: nil, closeSeconds: 120, guideSeconds: 60)
        #expect(closing == SessionPlan(minutes: 10, pattern: nil, closeSeconds: 120))
        #expect(GuidedStart.saved(.natural, defaults: Self.defaults(["guidedStart.natural": "3,10"])).minutes == nil)
    }

    @Test func theSummaryCountsTheGuidedBreaths() {
        let plan = Self.plan(minutes: 20, guide: 3)
        let cycle = plan.pattern!.cycle
        #expect(plan.guidedCycles == Int((180 / cycle).rounded(.up)))
        #expect(plan.moment(at: plan.totalDuration - 1).cycleIndex == plan.guidedCycles)
    }

    // MARK: What's heard

    @Test func theBreathFallsSilentButBellsAndBackgroundPlayOn() {
        let plan = Self.plan(minutes: 3, guide: 1, minuteBells: true)
        // Past the cutoff a sit with no background or minute bells is silent.
        let (quiet, quietClock) = RenderedSit.voice(Self.plan(minutes: 3, guide: 1), startAt: plan.guidanceEnd)
        #expect(RenderedSit(quiet, clock: quietClock, seconds: 20).peak() < 1e-4)
        // The background sound carries on.
        let (bowl, bowlClock) = RenderedSit.voice(plan, startAt: plan.guidanceEnd, background: SessionAudioTests.bowl)
        #expect(RenderedSit(bowl, clock: bowlClock, seconds: 20).rms() > 1e-4)
        // The minute bell at two minutes, and the closing bell, still ring.
        let (minute, minuteClock) = RenderedSit.voice(plan, startAt: plan.leadIn + 120 - 0.5)
        #expect(RenderedSit(minute, clock: minuteClock, seconds: 2).peak(from: plan.leadIn + 120) > 0.01)
        let (bell, bellClock) = RenderedSit.voice(plan, startAt: plan.totalDuration - 0.5)
        #expect(RenderedSit(bell, clock: bellClock, seconds: 2).peak(from: plan.totalDuration) > 0.05)
    }

    @Test func pausingHoldsTheGuidanceWhereItWas() {
        let plan = Self.plan(minutes: 10, guide: 1)
        let (voice, clock) = RenderedSit.voice(plan, startAt: plan.guidanceEnd - 10)
        _ = RenderedSit(voice, clock: clock, seconds: 2)
        clock.paused.store(true, ordering: .relaxed)
        _ = RenderedSit(voice, clock: clock, seconds: 1)
        let pausedAt = clock.elapsed
        let cue = plan.breathCue(at: pausedAt)
        #expect(cue > 0)
        _ = RenderedSit(voice, clock: clock, seconds: 30)
        // Thirty seconds paused, and the guidance hasn't moved on.
        #expect(clock.elapsed == pausedAt)
        #expect(plan.breathCue(at: clock.elapsed) == cue)
        clock.paused.store(false, ordering: .relaxed)
        _ = RenderedSit(voice, clock: clock, seconds: 9)
        #expect(clock.elapsed > plan.guidanceEnd)
        #expect(plan.breathCue(at: clock.elapsed) == 0)
    }

    // MARK: Settings

    static func defaults(_ values: [String: String] = [:]) -> UserDefaults {
        let defaults = UserDefaults(suiteName: "GuidedStartTests.\(UUID().uuidString)")!
        for (key, value) in values { defaults.set(value, forKey: key) }
        return defaults
    }

    @Test func eachPracticeKeepsItsOwnWithItsCustomLength() {
        let defaults = Self.defaults([
            GuidedStart.storageKey(.cyclicSigh): GuidedStart(.three, custom: 12).rawValue,
            GuidedStart.storageKey(.box): GuidedStart(.custom, custom: 8).rawValue,
        ])
        #expect(GuidedStart.saved(.cyclicSigh, defaults: defaults) == GuidedStart(.three, custom: 12))
        #expect(GuidedStart.saved(.cyclicSigh, defaults: defaults).minutes == 3)
        #expect(GuidedStart.saved(.box, defaults: defaults).minutes == 8)
        #expect(GuidedStart(rawValue: "whole,10") == GuidedStart())
        #expect(GuidedStart(rawValue: "custom,500")?.custom == GuidedStart.customRange.upperBound)
        #expect(GuidedStart(rawValue: "7,10") == nil)
        #expect(GuidedStart.saved(.box, defaults: Self.defaults()) == GuidedStart())
    }

    @Test @MainActor func itSyncsAndResetsWithItsPractice() {
        let synced = Set(SettingsSync.syncedKeys)
        for mode in [SessionMode.cyclicSigh, .box] {
            #expect(synced.contains(GuidedStart.storageKey(mode)))
            #expect(SettingChanges.practiceKeys(mode).contains(GuidedStart.storageKey(mode)))
        }
        #expect(!synced.contains(GuidedStart.storageKey(.natural)))
        let defaults = Self.defaults([GuidedStart.storageKey(.box): GuidedStart(.one).rawValue])
        let changes = SettingChanges(defaults: defaults)
        #expect(changes.practice(.box))
        #expect(!changes.practice(.cyclicSigh))
        changes.resetPractice(.box)
        #expect(GuidedStart.saved(.box, defaults: defaults) == GuidedStart())
    }

    @Test func theRecipeSaysHowLongItGuides() {
        #expect(SitRecipe(mode: .cyclicSigh, guidedStart: GuidedStart(.three)).line.hasSuffix(" · guided for 3 min"))
        #expect(SitRecipe(mode: .box, guidedStart: GuidedStart(.custom, custom: 8)).parts.contains("guided for 8 min"))
        #expect(!SitRecipe(mode: .cyclicSigh).line.contains("guided"))
        #expect(!SitRecipe(mode: .natural, guidedStart: GuidedStart(.three)).line.contains("guided"))
    }
}
