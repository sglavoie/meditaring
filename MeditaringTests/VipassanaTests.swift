import Foundation
import Testing
@testable import Meditaring

/// Body scan's patterns (up, down, sweeps) and the closing wishes Natural breath and Body scan can end with.
struct ScanPatternTests {
    // MARK: Settings

    @Test func upUntilAnotherPatternIsChosen() {
        let defaults = UserDefaults(suiteName: "scanPatternTest")!
        defaults.removePersistentDomain(forName: "scanPatternTest")
        #expect(ScanPattern.saved(defaults: defaults) == .up)
        defaults.set("sweeps", forKey: ScanPattern.storageKey)
        #expect(ScanPattern.saved(defaults: defaults) == .sweeps)
        defaults.set("sideways", forKey: ScanPattern.storageKey)
        #expect(ScanPattern.saved(defaults: defaults) == .up)
    }

    @Test func sweepMinutesStayInRange() {
        let defaults = UserDefaults(suiteName: "sweepMinutesTest")!
        defaults.removePersistentDomain(forName: "sweepMinutesTest")
        #expect(SweepMinutes.saved(defaults: defaults) == 3)
        defaults.set(40, forKey: SweepMinutes.storageKey)
        #expect(SweepMinutes.saved(defaults: defaults) == 10)
        defaults.set(0, forKey: SweepMinutes.storageKey)
        #expect(SweepMinutes.saved(defaults: defaults) == 1)
    }

    // MARK: Down

    @Test func downTakesTheUsualPartsFromTheHeadAndEndsWithTheWholeBody() {
        let order = SessionMode.bodyScan.focusOrder(count: 10, falling: true)
        #expect(order == [8, 7, 6, 5, 4, 3, 2, 1, 0, 9])
        // The meditator's own number of parts has no names to reorder.
        #expect(SessionMode.bodyScan.focusOrder(count: 5, falling: true) == [0, 1, 2, 3, 4])
        #expect(SessionMode.bodyScan.focusOrder(count: 10, falling: false) == Array(0..<10))
    }

    @Test func downsBellsFall() {
        let plan = SessionPlan(minutes: 10, pattern: nil, focuses: 10, focusesFall: true)
        let bells = (0..<plan.markCount).compactMap { plan.mark($0)?.bell }
        #expect(bells == Array((0..<10).reversed()))
        let rising = SessionPlan(minutes: 10, pattern: nil, focuses: 10)
        #expect((0..<rising.markCount).compactMap { rising.mark($0)?.bell } == Array(0..<10))
    }

    @Test func downsScreenNamesTheHeadFirst() {
        let plan = SessionPlan(minutes: 10, pattern: nil, focuses: 10, focusesFall: true)
        let first = plan.moment(at: plan.leadIn + 1)
        #expect(SessionMode.bodyScan.focusPrompt(first, in: plan) == "feel the face and head")
        let last = plan.moment(at: plan.totalDuration - 1)
        #expect(SessionMode.bodyScan.focusPrompt(last, in: plan) == "feel the whole body")
    }

    // MARK: Sweeps

    @Test func sweepsAlternateDownAndUpThenRestWithTheWholeBody() {
        // 20 minutes: 19 of sweeping, then a minute's rest. Three-minute sweeps begin every 3 minutes,
        // the last at 18 minutes, which carries on until the rest.
        let plan = SessionPlan(minutes: 20, pattern: nil, focuses: 10, sweepSeconds: 180)
        #expect(plan.focuses == SessionPlan.sweepFocuses)
        #expect(plan.restDuration == 60)
        #expect(plan.sweepCount == 7)
        #expect(plan.markCount == 8)
        let marks = (0..<plan.markCount).compactMap(plan.mark)
        #expect(marks.map(\.focus) == [0, 1, 0, 1, 0, 1, 0, 2])
        // High bell at the head, low at the feet, the one between for the whole body.
        #expect(marks.map(\.bell) == [2, 0, 2, 0, 2, 0, 2, 1])
        #expect(marks.last?.start == plan.totalDuration - 60)
        #expect(plan.moment(at: plan.leadIn + 1).focus == SessionPlan.sweepDown)
        #expect(plan.moment(at: plan.leadIn + 181).focus == SessionPlan.sweepUp)
        #expect(plan.moment(at: plan.totalDuration - 30).focus == SessionPlan.wholeBody)
        #expect(plan.moment(at: plan.totalDuration + 1).phase == .finished)
    }

    @Test func aSweepTooCloseToTheRestIsNotBegun() {
        // 10 minutes: 9 of sweeping. Three-minute sweeps begin at 0, 3 and 6 minutes; the next would
        // begin at 9, right on the rest, so it isn't.
        let plan = SessionPlan(minutes: 10, pattern: nil, focuses: 10, sweepSeconds: 180)
        #expect(plan.sweepCount == 3)
        // One sweep always happens, however short the sit.
        let short = SessionPlan(minutes: 1, pattern: nil, focuses: 10, sweepSeconds: 600)
        #expect(short.sweepCount == 1)
        #expect(short.restDuration == 15)
    }

    @Test func openEndedSweepsGoOnUntilTheSitIsEnded() {
        let plan = SessionPlan(minutes: nil, pattern: nil, focuses: 10, sweepSeconds: 120)
        #expect(plan.isOpenEnded)
        #expect(plan.restDuration == 0)
        let hourIn = plan.moment(at: plan.leadIn + 3600 + 1)
        #expect(hourIn.phase == .focus && hourIn.focus == SessionPlan.sweepDown)
        #expect(plan.moment(at: plan.leadIn + 3600 + 121).focus == SessionPlan.sweepUp)
    }

    @Test func sweepsScreenSaysWhichWay() {
        let plan = SessionPlan(minutes: 20, pattern: nil, focuses: 10, sweepSeconds: 180)
        #expect(SessionMode.bodyScan.focusPrompt(plan.moment(at: plan.leadIn + 1), in: plan) == "sweeping down")
        #expect(SessionMode.bodyScan.focusPrompt(plan.moment(at: plan.leadIn + 200), in: plan) == "sweeping up")
        #expect(SessionMode.bodyScan.focusPrompt(plan.moment(at: plan.totalDuration - 1), in: plan) == "feel the whole body")
    }

    @Test func onlyABodyScanThatSweepsCanBeOpenEnded() {
        #expect(LengthChoice.offersOpen(.bodyScan, scan: .sweeps))
        #expect(!LengthChoice.offersOpen(.bodyScan, scan: .up))
        #expect(!LengthChoice.offersOpen(.bodyScan, scan: .down))
        #expect(!LengthChoice.offersOpen(.lovingKindness, scan: .sweeps))
        #expect(LengthChoice.offersOpen(.openAwareness, scan: .up))
        #expect(LengthChoice.open.available(for: .bodyScan, scan: .up) == .custom)
        #expect(LengthChoice.open.available(for: .bodyScan, scan: .sweeps) == .open)
    }

    // MARK: The line above the lengths

    @Test func theLineNamesThePattern() {
        #expect(SitRecipe(mode: .bodyScan, scanPattern: .down).line == "Falling bells, 10 parts from the head")
        #expect(SitRecipe(mode: .bodyScan, focusCue: .voice, scanPattern: .down).line == "Each part named, from the head")
        #expect(SitRecipe(mode: .bodyScan, focusCue: .voice, scanPattern: .sweeps, sweepMinutes: 4).line
                == "Sweeps, 4 min each way")
        // Loving-kindness has no pattern, whatever Body scan's is.
        #expect(SitRecipe(mode: .lovingKindness, scanPattern: .sweeps).line == "Rising bells")
    }

    @Test func theLineNamesTheClose() {
        let close = MettaClose(isOn: true, minutes: 3)
        #expect(SitRecipe(mode: .natural, mettaClose: close, remindsToAllow: false).line == "Mettā to close, 3 min")
        #expect(SitRecipe(mode: .bodyScan, mettaClose: close).line == "Rising bells, 10 parts · mettā to close, 3 min")
        #expect(SitRecipe(mode: .box, mettaClose: close).line == "In 4, hold 4, out 4, hold 4")
    }
}

struct MettaCloseTests {
    @Test func offIfNotTurnedOnAndOnlyWhereOffered() {
        let defaults = UserDefaults(suiteName: "mettaCloseTest")!
        defaults.removePersistentDomain(forName: "mettaCloseTest")
        #expect(!MettaClose.saved(.natural, defaults: defaults).isOn)
        defaults.set("1,3,0", forKey: MettaClose.storageKey(.natural))
        #expect(MettaClose.saved(.natural, defaults: defaults) == MettaClose(isOn: true, minutes: 3, speaks: false))
        defaults.set("1,3,1", forKey: MettaClose.storageKey(.box))
        #expect(!MettaClose.saved(.box, defaults: defaults).isOn)
        defaults.set("1,9,1", forKey: MettaClose.storageKey(.bodyScan))
        #expect(!MettaClose.saved(.bodyScan, defaults: defaults).isOn)
        #expect(Set(SessionMode.allCases.filter(\.offersMettaClose)) == [.natural, .bodyScan])
    }

    @Test func takesTheLastMinutesBeforeTheBell() {
        let plan = SessionPlan(minutes: 10, pattern: nil, closeSeconds: 120)
        #expect(plan.closeSeconds == 120)
        #expect(plan.closeStart == plan.totalDuration - 120)
        #expect(plan.moment(at: plan.totalDuration - 121).phase == .open)
        let closing = plan.moment(at: plan.totalDuration - 60)
        #expect(closing.phase == .closing && abs(closing.progress - 0.5) < 1e-9)
        #expect(plan.moment(at: plan.totalDuration + 1).phase == .finished)
    }

    @Test func neverTakesMoreThanTwoFifthsOfTheSit() {
        let plan = SessionPlan(minutes: 3, pattern: nil, closeSeconds: 180)
        #expect(plan.closeSeconds == 72)
    }

    @Test func noCloseWithoutAnEndOrWithAPacedBreath() {
        #expect(SessionPlan(minutes: nil, pattern: nil, closeSeconds: 120).closeStart == nil)
        #expect(SessionPlan(minutes: 10, pattern: .cyclicSigh(), closeSeconds: 120).closeStart == nil)
    }

    @Test func aScanSharesOnlyTheTimeBeforeTheClose() {
        let plan = SessionPlan(minutes: 12, pattern: nil, focuses: 10, closeSeconds: 120)
        #expect(plan.focusSeconds == 60)
        #expect(plan.moment(at: plan.totalDuration - 121).focus == 9)
        #expect(plan.markIndex(at: plan.totalDuration - 60) == nil)
        let sweeps = SessionPlan(minutes: 12, pattern: nil, focuses: 10, sweepSeconds: 180, closeSeconds: 120)
        #expect(sweeps.mark(sweeps.sweepCount)?.start == sweeps.closeStart! - 60)
    }

    @Test func theCountIsHandedBackBeforeTheClose() {
        let plan = SessionPlan(minutes: 10, pattern: nil, countSeconds: 6, closeSeconds: 120)
        #expect(plan.count(at: plan.closeStart! - 1) != nil)
        #expect(plan.count(at: plan.closeStart! + 1) == nil)
        #expect(plan.breathCue(at: plan.closeStart!) == 0)
        #expect(plan.breathCue(at: plan.closeStart! - plan.releaseDuration - 1) == 1)
    }

    @Test func theWishIsALineTheVoiceRecords() {
        #expect(MettaClose.clipName == SessionMode.clipName(MettaClose.wish))
    }
}

struct VipassanaSettingsTests {
    @MainActor @Test func resetAndSyncCoverThePatternAndTheClose() {
        let scan = Set(SettingChanges.practiceKeys(.bodyScan))
        #expect(scan.isSuperset(of: [ScanPattern.storageKey, SweepMinutes.storageKey, MettaClose.storageKey(.bodyScan)]))
        #expect(SettingChanges.practiceKeys(.natural).contains(MettaClose.storageKey(.natural)))
        #expect(!SettingChanges.practiceKeys(.box).contains(MettaClose.storageKey(.box)))
        let synced = Set(SettingsSync.syncedKeys)
        #expect(synced.isSuperset(of: [ScanPattern.storageKey, SweepMinutes.storageKey,
                                       MettaClose.storageKey(.natural), MettaClose.storageKey(.bodyScan)]))
    }

    @MainActor @Test func aPatternOtherThanUpIsAChange() {
        let defaults = UserDefaults(suiteName: "scanChangesTest")!
        defaults.removePersistentDomain(forName: "scanChangesTest")
        let changes = SettingChanges(defaults: defaults)
        #expect(!changes.practice(.bodyScan))
        defaults.set(ScanPattern.down.rawValue, forKey: ScanPattern.storageKey)
        #expect(changes.scanPattern(.bodyScan))
        #expect(!changes.scanPattern(.lovingKindness))
        defaults.removeObject(forKey: ScanPattern.storageKey)
        defaults.set(MettaClose(isOn: true, minutes: 2).rawValue, forKey: MettaClose.storageKey(.natural))
        #expect(changes.practice(.natural))
    }
}
