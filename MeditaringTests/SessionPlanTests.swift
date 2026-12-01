import Foundation
import Testing
@testable import Meditaring

struct SessionPlanTests {
    let plan = SessionPlan(minutes: 5, pattern: .cyclicSigh())

    @Test func roundsUpToWholeBreaths() {
        #expect(plan.cycles == 30)
        #expect(SessionPlan(minutes: 3, pattern: .cyclicSigh(exhale: 7)).cycles == 17)
        #expect(plan.totalDuration == plan.leadIn + 300)
    }

    @Test func walksThroughTheCyclicSigh() {
        let start = plan.leadIn
        #expect(plan.moment(at: 1).phase == .settling)
        #expect(plan.moment(at: start + 0.5).phase == .inhale)
        #expect(plan.moment(at: start + 3.5).phase == .topUp)
        #expect(plan.moment(at: start + 5).phase == .exhale)
        let second = plan.moment(at: start + 10.2)
        #expect(second.phase == .inhale && second.cycleIndex == 1)
        #expect(abs(second.progress - 0.2 / 3) < 1e-9)
    }

    @Test func progressIsWithinThePhase() {
        let moment = plan.moment(at: plan.leadIn + 4 + 3)
        #expect(moment.phase == .exhale)
        #expect(abs(moment.progress - 0.5) < 1e-9)
    }

    @Test func finishesAfterTheLastExhale() {
        #expect(plan.moment(at: plan.totalDuration - 0.01).phase == .exhale)
        #expect(plan.moment(at: plan.totalDuration - 0.01).cycleIndex == 29)
        #expect(plan.moment(at: plan.totalDuration) == BreathMoment(phase: .finished, cycleIndex: 30, progress: 1))
    }
}

struct NaturalPlanTests {
    let plan = SessionPlan(minutes: 5, pattern: SessionMode.natural.pattern())

    @Test func lastsExactlyTheChosenLength() {
        #expect(plan.pattern == nil)
        #expect(plan.cycles == 0)
        #expect(plan.totalDuration == plan.leadIn + 300)
    }

    @Test func isOpenBreathingAfterTheLeadIn() {
        #expect(plan.moment(at: 1).phase == .settling)
        let middle = plan.moment(at: plan.leadIn + 150)
        #expect(middle.phase == .open && middle.cycleIndex == 0)
        #expect(abs(middle.progress - 0.5) < 1e-9)
        #expect(plan.moment(at: plan.totalDuration).phase == .finished)
    }
}

struct SessionModeTests {
    @Test func naturalIsTheDefaultAndUnpaced() {
        #expect(SessionMode.default == .natural)
        #expect(SessionMode.natural.pattern() == nil)
        #expect(SessionMode.cyclicSigh.pattern() == .cyclicSigh())
    }
}

struct FocusPlanTests {
    let plan = SessionPlan(minutes: 5, pattern: nil, focuses: SessionMode.bodyScan.focuses.count)

    @Test func sharesTheSitEquallyBetweenTheFocuses() {
        #expect(plan.focuses == 10)
        #expect(plan.focusSeconds == 30)
        #expect(plan.totalDuration == plan.leadIn + 300)
        #expect(plan.moment(at: 1).phase == .settling)
        let first = plan.moment(at: plan.leadIn + 15)
        #expect(first.phase == .focus && first.focus == 0 && abs(first.progress - 0.5) < 1e-9)
        #expect(plan.moment(at: plan.leadIn + 30).focus == 1)
        let last = plan.moment(at: plan.totalDuration - 0.01)
        #expect(last.phase == .focus && last.focus == 9)
        #expect(plan.moment(at: plan.totalDuration).phase == .finished)
    }

    @Test func knowsWhenEachFocusBegan() {
        #expect(plan.focusStart(at: 2) == nil)
        #expect(plan.focusStart(at: plan.leadIn + 75) == plan.leadIn + 60)
        #expect(plan.focusStart(at: plan.totalDuration + 1) == nil)
    }

    @Test func aPacedSitIgnoresFocuses() {
        let paced = SessionPlan(minutes: 5, pattern: .cyclicSigh(), focuses: 4)
        #expect(paced.focuses == 0)
        #expect(paced.moment(at: paced.leadIn + 0.5).phase == .inhale)
    }

    @Test func openAwarenessIsOneFocusAndCarriesOnAfterTheBell() {
        let open = SessionPlan(minutes: 5, pattern: SessionMode.openAwareness.pattern(),
                               focuses: SessionMode.openAwareness.focuses.count, continuesAfterBell: true)
        #expect(open.moment(at: open.leadIn + 200) == BreathMoment(phase: .focus, cycleIndex: 0,
                                                                   progress: 200.0 / 300, focus: 0))
        #expect(open.moment(at: open.totalDuration + 10).phase == .overtime)
    }

    @Test func theCueClimbsAnOctave() {
        #expect(CueVoice.focusCueFrequency(index: 0, of: 10) == 196)
        #expect(abs(CueVoice.focusCueFrequency(index: 9, of: 10) - 392) < 1e-9)
        #expect(CueVoice.focusCueFrequency(index: 0, of: 1) > 196)
    }
}

struct NewPracticeTests {
    @Test func onlyTheBreathPracticesHaveNoFocuses() {
        for mode in SessionMode.allCases {
            #expect(mode.isBreathPractice == mode.focuses.isEmpty)
        }
    }

    @Test func theNewPracticesAreUnpacedWithoutTiming() {
        for mode in [SessionMode.bodyScan, .lovingKindness, .openAwareness] {
            #expect(mode.pattern() == nil)
            #expect(mode.timing() == nil)
            #expect(mode.storedTiming("") == nil)
        }
    }

    @Test func lovingKindnessWidensFromYourselfToEveryone() {
        #expect(SessionMode.lovingKindness.focuses.first == "yourself")
        #expect(SessionMode.lovingKindness.focuses.last == "all beings")
        #expect(SessionMode.bodyScan.focuses.first == "the feet")
    }

    @Test func theVoiceSaysJustTheName() {
        #expect(SessionMode.bodyScan.spokenFocuses.prefix(2) == ["feet", "lower legs"])
        #expect(SessionMode.bodyScan.spokenFocuses.last == "whole body")
        #expect(SessionMode.lovingKindness.spokenFocuses == SessionMode.lovingKindness.focuses)
        #expect(SessionMode.openAwareness.spokenFocuses == ["open awareness"])
        for mode in SessionMode.allCases {
            #expect(mode.spokenFocuses.count == mode.focuses.count)
        }
    }

    @Test func theSitScreenWordsEachFocus() {
        for mode in SessionMode.allCases {
            #expect(mode.focusPrompts.count == mode.focuses.count)
            #expect(mode.listedFocuses.count == mode.focuses.count)
        }
        #expect(SessionMode.bodyScan.focusPrompts.first == "feel the feet")
        #expect(SessionMode.lovingKindness.focusPrompts.first == "wish yourself well")
        #expect(SessionMode.openAwareness.focusPrompts == ["rest with whatever arises"])
    }

    @Test func speakingIsOnUntilTurnedOff() {
        let defaults = UserDefaults(suiteName: "speaksFocusesTest")!
        defaults.removePersistentDomain(forName: "speaksFocusesTest")
        #expect(SessionController.speaksFocuses(.bodyScan, defaults: defaults))
        defaults.set(false, forKey: SessionController.speaksFocusesKey(.bodyScan))
        #expect(!SessionController.speaksFocuses(.bodyScan, defaults: defaults))
        #expect(SessionController.speaksFocuses(.lovingKindness, defaults: defaults))
    }

    @Test func remindingToAllowIsOnUntilTurnedOffAndOnlyWhereThereIsAReminder() {
        let defaults = UserDefaults(suiteName: "remindsToAllowTest")!
        defaults.removePersistentDomain(forName: "remindsToAllowTest")
        #expect(SessionController.remindsToAllow(.natural, defaults: defaults))
        #expect(SessionController.remindsToAllow(.openAwareness, defaults: defaults))
        defaults.set(false, forKey: SessionController.remindsToAllowKey(.natural))
        #expect(!SessionController.remindsToAllow(.natural, defaults: defaults))
        #expect(SessionController.remindsToAllow(.openAwareness, defaults: defaults))
        #expect(!SessionController.remindsToAllow(.box, defaults: defaults))
        defaults.set(true, forKey: SessionController.remindsToAllowKey(.box))
        #expect(!SessionController.remindsToAllow(.box, defaults: defaults))
    }

    @Test func onlyThePracticesWithoutLaterCuesHaveAnAllowingReminder() {
        let reminded = SessionMode.allCases.filter { $0.allowingReminder != nil }
        #expect(Set(reminded) == [.natural, .openAwareness])
        #expect(SessionMode.natural.allowingReminderClipName == "let-it-be")
        #expect(SessionMode.box.allowingReminderClipName == nil)
    }

    /// Each language's `Design/Voice/lines/<lang>.txt`, as clip ID and words.
    private func voiceLines(_ language: String) throws -> [(id: String, words: String)] {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
            .appendingPathComponent("../Design/Voice/lines/\(language).txt")
        return try String(contentsOf: url, encoding: .utf8).split(separator: "\n").compactMap { line in
            let parts = line.split(separator: "\t", maxSplits: 1).map(String.init)
            return parts.count == 2 ? (parts[0], parts[1]) : nil
        }
    }

    @Test func linesFileHasEveryLineTheVoiceCanSayAndTheWordsItSays() throws {
        let lines = Dictionary(uniqueKeysWithValues: try voiceLines("en").map { ($0.id, $0.words) })
        for mode in SessionMode.allCases {
            for (name, words) in zip(mode.focusClipNames, mode.spokenFocuses) {
                #expect(lines[name] == words)
            }
            if let name = mode.allowingReminderClipName {
                #expect(lines[name] == mode.allowingReminder)
            }
        }
        #expect(lines[MettaClose.clipName] == MettaClose.wish)
    }

    /// Recorded and synthesized, a language says the same words: its lines file and the catalog agree.
    @Test(arguments: ["fr", "es"])
    func everyLanguageRecordsTheSameLinesAsTheCatalogSays(_ language: String) throws {
        let english = try voiceLines("en")
        let lines = try voiceLines(language)
        #expect(lines.map(\.id) == english.map(\.id))
        let path = try #require(Bundle.main.path(forResource: language, ofType: "lproj"))
        let catalog = try #require(Bundle(path: path))
        for (line, original) in zip(lines, english) {
            let said = catalog.localizedString(forKey: original.words, value: nil, table: nil)
            #expect(said == line.words, "\(line.id)")
        }
    }

    @Test func clipNamesStayEnglishWhateverTheLanguage() {
        #expect(SessionMode.openAwareness.focusClipNames == ["open-awareness"])
        #expect(SessionMode.lovingKindness.focusClipNames.first == "yourself")
        #expect(SessionMode.natural.allowingReminderClipName == "let-it-be")
    }
}

struct ReminderPlanTests {
    @Test func comesHalfwayThroughTheSit() {
        let plan = SessionPlan(minutes: 5, pattern: nil, reminder: true)
        #expect(plan.reminderAt == plan.leadIn + 150)
    }

    @Test func isOnlyThereWhenAskedForAndTheSitIsUnpaced() {
        #expect(SessionPlan(minutes: 5, pattern: nil).reminderAt == nil)
        #expect(SessionPlan(minutes: 5, pattern: .cyclicSigh(), reminder: true).reminderAt == nil)
    }

    @Test func stepsOffAMinuteBell() {
        // Halfway through ten minutes is the fifth minute's bell, so it comes 20 s after it.
        let plan = SessionPlan(minutes: 10, pattern: nil, minuteBells: true, reminder: true)
        #expect(plan.reminderAt == plan.leadIn + 300 + SessionPlan.reminderBellGap)
        // Halfway through five minutes falls between two bells, and stays there.
        let odd = SessionPlan(minutes: 5, pattern: nil, minuteBells: true, reminder: true)
        #expect(odd.reminderAt == odd.leadIn + 150)
        // Without minute bells, a whole minute is fine.
        let quiet = SessionPlan(minutes: 10, pattern: nil, reminder: true)
        #expect(quiet.reminderAt == quiet.leadIn + 300)
    }

    @Test func aOneMinuteSitStillHasRoomForIt() {
        let plan = SessionPlan(minutes: 1, pattern: nil, minuteBells: true, reminder: true)
        #expect(plan.reminderAt == plan.leadIn + 30)
        #expect(plan.reminderAt! < plan.totalDuration)
    }
}

struct BoxPlanTests {
    @Test func walksTheFourSidesInOrder() {
        let timing = BoxTiming(inhale: 4, holdIn: 2, exhale: 6, holdOut: 3)
        let plan = SessionPlan(minutes: 1, pattern: SessionMode.box.pattern(box: timing))
        let start = plan.leadIn
        #expect(plan.cycles == 4) // 60 s / 15 s
        #expect(plan.moment(at: start + 1).phase == .inhale)
        #expect(plan.moment(at: start + 5).phase == .holdIn)
        #expect(plan.moment(at: start + 7).phase == .exhale)
        let empty = plan.moment(at: start + 13.5)
        #expect(empty.phase == .holdOut && abs(empty.progress - 0.5) < 1e-9)
        #expect(plan.moment(at: start + 15).cycleIndex == 1)
        #expect(plan.moment(at: plan.totalDuration - 0.01).phase == .holdOut)
    }

    @Test func skipsHoldsSetToZero() {
        let pattern = BreathPattern.box(BoxTiming(inhale: 4, holdIn: 0, exhale: 4, holdOut: 0))
        #expect(pattern.steps.map(\.phase) == [.inhale, .exhale])
        #expect(pattern.cycle == 8)
    }

    @Test func storesAsTextAndRejectsBadValues() {
        let timing = BoxTiming(inhale: 5, holdIn: 0, exhale: 7, holdOut: 2)
        #expect(BoxTiming(rawValue: timing.rawValue) == timing)
        #expect(BoxTiming(rawValue: "4,4,4") == nil)
        #expect(BoxTiming(rawValue: "1,4,4,4") == nil) // a breath under 2 s
        #expect(BoxTiming(rawValue: "4,4,4,-1") == nil)
    }

    @Test func boxRecordsItsTiming() {
        let timing = BoxTiming(inhale: 5, holdIn: 0, exhale: 7, holdOut: 2)
        #expect(SessionMode.box.timing(box: timing) == "5,0,7,2")
        #expect(SessionMode.box.timingLabel("5,0,7,2") == "5 · 0 · 7 · 2 s")
        #expect(SessionMode.natural.timing(box: timing) == nil)
    }

    @Test func cyclicSighRecordsItsTiming() {
        let sigh = SighTiming(inhale: 4, exhale: 8)
        #expect(SessionMode.cyclicSigh.timing(sigh: sigh) == "4,8")
        #expect(SessionMode.cyclicSigh.timingLabel("4,8") == "4 + 1 in · 8 out s")
        #expect(SessionMode.cyclicSigh.pattern(sigh: sigh) == .cyclicSigh(inhale: 4, topUp: 1, exhale: 8))
        #expect(SessionMode.cyclicSigh.pattern() == .cyclicSigh())
    }

    @Test func oldCyclicSighsReadAsTheOriginalTiming() {
        #expect(SessionMode.cyclicSigh.storedTiming("") == "3,6")
        #expect(SessionMode.cyclicSigh.storedTiming("4,8") == "4,8")
        #expect(SessionMode.natural.storedTiming("") == nil)
        #expect(SessionMode.box.storedTiming("") == nil)
    }

    @Test func sighTimingRoundTripsAndRejectsOutOfRange() {
        let sigh = SighTiming(inhale: 5, exhale: 12)
        #expect(SighTiming(rawValue: sigh.rawValue) == sigh)
        #expect(SighTiming(rawValue: "1,6") == nil)
        #expect(SighTiming(rawValue: "3,16") == nil)
        #expect(SighTiming(rawValue: "3,6,1") == nil)
        #expect(SighTiming().cycle == 10)
    }

    @Test func sighNotesAShortExhale() {
        #expect(!SighTiming().exhaleIsShort)
        #expect(SighTiming(inhale: 4, exhale: 5).exhaleIsShort)
        #expect(!SighTiming(inhale: 4, exhale: 6).exhaleIsShort)
    }

    @Test func boxNotesAShortExhaleAndALongHold() {
        #expect(!BoxTiming().exhaleIsShort)
        #expect(!BoxTiming().holdIsLong)
        #expect(BoxTiming(inhale: 8, holdIn: 0, exhale: 2, holdOut: 0).exhaleIsShort)
        #expect(BoxTiming(inhale: 2, holdIn: 10, exhale: 2, holdOut: 10).holdIsLong)
        #expect(!BoxTiming(inhale: 4, holdIn: 7, exhale: 8, holdOut: 0).holdIsLong)
    }
}

struct CatchLogTests {
    @Test func ignoresPressesTooCloseTogether() {
        var log = CatchLog()
        let recorded = [10, 10.3, 11].map { log.record(at: $0) }
        #expect(recorded == [true, false, true])
        #expect(log.offsets == [10, 11])
    }

    @Test func undoTakesBackTheLastReturnOnly() {
        var log = CatchLog()
        let nothingYet = log.undoLast()
        #expect(!nothingYet)
        log.record(at: 10)
        log.record(at: 20)
        let first = log.undoLast()
        #expect(first)
        #expect(log.offsets == [10])
        // Only once: the return before it stays.
        let again = log.undoLast()
        #expect(!again)
        #expect(log.offsets == [10])
        // A new return can be undone in its turn.
        log.record(at: 30)
        #expect(log.canUndo)
        let next = log.undoLast()
        #expect(next)
        #expect(log.offsets == [10])
    }

    @Test func spacingCountsFromTheReturnsKept() {
        var log = CatchLog()
        log.record(at: 10)
        log.record(at: 20)
        log.undoLast()
        // Close to the return taken back, but not to the one kept, so it counts.
        let counted = log.record(at: 20.3)
        #expect(counted)
        #expect(log.offsets == [10, 20.3])
        // Too close to count leaves the last return the one to undo.
        let tooClose = log.record(at: 20.5)
        #expect(!tooClose)
        let undone = log.undoLast()
        #expect(undone)
        #expect(log.offsets == [10])
    }

    @Test func fewerReturnsKeepsTheEarliest() {
        #expect(CatchLog.adjusted([30, 10, 20], to: 2, duration: 60) == [10, 20])
        #expect(CatchLog.adjusted([10, 20], to: 0, duration: 60) == [])
        #expect(CatchLog.adjusted([10, 20], to: 2, duration: 60) == [10, 20])
    }

    @Test func addedReturnsFillTheWidestGaps() {
        #expect(CatchLog.adjusted([], to: 1, duration: 60) == [30])
        #expect(CatchLog.adjusted([], to: 3, duration: 80) == [20, 40, 60])
        // The gap after 10 is the widest, then the one before it is.
        #expect(CatchLog.adjusted([10], to: 2, duration: 100) == [10, 55])
        #expect(CatchLog.adjusted([10], to: 3, duration: 100) == [10, 32.5, 55])
    }
}

struct OvertimePlanTests {
    let plan = SessionPlan(minutes: 5, pattern: .cyclicSigh(), continuesAfterBell: true)

    @Test func carriesOnUnpacedAfterTheBell() {
        #expect(plan.moment(at: plan.totalDuration - 0.01).phase == .exhale)
        #expect(plan.moment(at: plan.totalDuration) == BreathMoment(phase: .overtime, cycleIndex: 30, progress: 0))
        #expect(plan.moment(at: plan.totalDuration + 600).phase == .overtime)
    }

    @Test func countsTheExtraTimeInTheSit() {
        let sat = plan.sitSeconds(elapsed: plan.totalDuration + 240)
        #expect(sat == plan.totalDuration + 240)
        #expect(plan.extraSeconds(sitSeconds: sat) == 240)
        #expect(plan.extraSeconds(sitSeconds: 100) == 0)
    }

    @Test func stopsCountingAtTheLimit() {
        let sat = plan.sitSeconds(elapsed: plan.totalDuration + SessionPlan.overtimeLimit + 50)
        #expect(plan.extraSeconds(sitSeconds: sat) == SessionPlan.overtimeLimit)
    }

    @Test func aSitThatEndsAtTheBellHasNoExtraTime() {
        let plain = SessionPlan(minutes: 5, pattern: .cyclicSigh())
        let sat = plain.sitSeconds(elapsed: plain.totalDuration + 3)
        #expect(sat == plain.totalDuration)
        #expect(plain.extraSeconds(sitSeconds: sat) == 0)
    }
}

struct MinuteBellTests {
    @Test func offByDefault() {
        let plan = SessionPlan(minutes: 5, pattern: nil)
        #expect(plan.minuteBell(at: plan.leadIn + 61) == nil)
    }

    @Test func ringsEachMinuteFromTheFirstBreath() {
        let plan = SessionPlan(minutes: 5, pattern: nil, minuteBells: true)
        #expect(plan.minuteBell(at: plan.leadIn + 59.9) == nil)
        #expect(plan.minuteBell(at: plan.leadIn + 60)?.minute == 1)
        #expect(plan.minuteBell(at: plan.leadIn + 61)?.time == plan.leadIn + 60)
        #expect(plan.minuteBell(at: plan.leadIn + 240.5)?.minute == 4)
    }

    @Test func leavesTheClosingBellAlone() {
        // The fifth minute is the closing bell itself, and a sit that ends there rings nothing after.
        let plan = SessionPlan(minutes: 5, pattern: nil, minuteBells: true)
        #expect(plan.minuteBell(at: plan.totalDuration) == nil)
        #expect(plan.minuteBell(at: plan.totalDuration + 61) == nil)
    }

    @Test func skipsAMinuteJustBeforeTheClosingBell() {
        // Box 10·10·10·10 rounds 5 minutes up to 320 s, so minute 5 lands 20 s before the bell and rings.
        let roomy = SessionPlan(minutes: 5, pattern: .box(BoxTiming(inhale: 10, holdIn: 10, exhale: 10, holdOut: 10)),
                                minuteBells: true)
        #expect(roomy.minuteBell(at: roomy.leadIn + 301)?.minute == 5)
        let close = SessionPlan(minutes: 1, pattern: .box(BoxTiming(inhale: 7, holdIn: 0, exhale: 7, holdOut: 0)),
                                minuteBells: true)
        // 1 minute rounds up to 5 breaths of 14 s: 70 s, so minute 1 lands 10 s before the bell.
        #expect(close.breathingDuration == 70)
        #expect(close.minuteBell(at: close.leadIn + 60.5)?.minute == 1)
        let tight = SessionPlan(minutes: 1, pattern: .box(BoxTiming(inhale: 4, holdIn: 4, exhale: 4, holdOut: 4)),
                                minuteBells: true)
        // 1 minute rounds up to 4 breaths of 16 s: 64 s, so minute 1 lands 4 s before the bell.
        #expect(tight.minuteBell(at: tight.leadIn + 60.5) == nil)
    }

    @Test func carriesOnAfterTheBellWhenTheSitDoes() {
        let plan = SessionPlan(minutes: 5, pattern: nil, continuesAfterBell: true, minuteBells: true)
        #expect(plan.minuteBell(at: plan.totalDuration + 1) == nil)
        #expect(plan.minuteBell(at: plan.totalDuration + 60.5)?.minute == 6)
    }
}
