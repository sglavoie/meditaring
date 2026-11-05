import Foundation
import HealthKit
import Testing
@testable import Meditaring

struct MoodTests {
    @Test func eachStepLandsInHealthsBandOfTheSameName() {
        let expected: [Mood: HKStateOfMind.ValenceClassification] = [
            .veryUnpleasant: .veryUnpleasant, .unpleasant: .unpleasant, .slightlyUnpleasant: .slightlyUnpleasant,
            .neutral: .neutral, .slightlyPleasant: .slightlyPleasant, .pleasant: .pleasant, .veryPleasant: .veryPleasant,
        ]
        for mood in Mood.allCases {
            #expect(HKStateOfMind.ValenceClassification(valence: mood.valence) == expected[mood])
        }
    }

    @Test func unknownStoredRatingsReadAsUnrated() {
        #expect(Mood(stored: nil) == nil)
        #expect(Mood(stored: 4) == nil)
        #expect(Mood(stored: -3) == .veryUnpleasant)
    }

    @Test func changesReadAsSteps() {
        #expect(Mood.change(1.25) == "+1.3 steps")
        #expect(Mood.change(1) == "+1 step")
        #expect(Mood.change(-0.5) == "−0.5 steps")
        #expect(Mood.change(0.04) == "no change")
        #expect(Mood.change(2) == "+2 steps")
    }

    @Test func averagesAreNamedByTheNearestStep() {
        #expect(Mood.nearest(1.6) == .pleasant)
        #expect(Mood.nearest(-0.4) == .neutral)
        #expect(Mood.nearest(9) == .veryPleasant)
    }
}

struct MoodChangeTests {
    func sit(_ mode: SessionMode, before: Int?, after: Int?) -> SitRecord {
        SitRecord(date: Date(timeIntervalSince1970: 1_655_280_000), seconds: 600, returns: 0, mode: mode,
                  completed: true, moodBefore: before, moodAfter: after)
    }

    @Test func averagesOnlySitsRatedBothTimes() {
        let stats = SitStats(records: [sit(.natural, before: -1, after: 2), sit(.natural, before: 0, after: 1),
                                       sit(.natural, before: 2, after: nil), sit(.natural, before: nil, after: -3)],
                             period: .all, mode: nil, now: Date(timeIntervalSince1970: 1_655_294_400))
        #expect(stats.mood.sits == 2)
        #expect(stats.mood.averageBefore == -0.5)
        #expect(stats.mood.averageAfter == 1.5)
        #expect(stats.mood.averageChange == 2)
    }

    @Test func keepsEachPracticesOwnChange() {
        let stats = SitStats(records: [sit(.cyclicSigh, before: -2, after: 1), sit(.box, before: 0, after: 0),
                                       sit(.cyclicSigh, before: 0, after: 1)],
                             period: .all, mode: nil, now: Date(timeIntervalSince1970: 1_655_294_400))
        let sigh = stats.byMode.first { $0.mode == .cyclicSigh }
        #expect(sigh?.mood.sits == 2)
        #expect(sigh?.mood.averageChange == 2)
        #expect(stats.byMode.first { $0.mode == .box }?.mood.averageChange == 0)
    }

    @Test func sitsKeepTheirRatingsThroughUndoAndRedo() {
        let sit = Sit(startedAt: .now, plannedSeconds: 300, mode: .natural, timing: nil)
        sit.moodBefore = -1
        sit.moodAfter = 2
        let back = sit.snapshot.makeSit()
        #expect(back.moodBefore == -1 && back.moodAfter == 2)
        #expect(Sit(startedAt: .now, plannedSeconds: 300, mode: .natural, timing: nil).record.moodBefore == nil)
    }
}

struct SittingIntervalsTests {
    let start = Date(timeIntervalSince1970: 1_000_000)

    @Test func anUnpausedSitIsOneStretch() {
        let intervals = HealthSync.sittingIntervals(start: start, sitSeconds: 600, pauses: [])
        #expect(intervals == [DateInterval(start: start, duration: 600)])
    }

    @Test func pausesSplitTheSitAndAreLeftOut() {
        let intervals = HealthSync.sittingIntervals(
            start: start, sitSeconds: 600,
            pauses: [SitPause(offset: 100, seconds: 30, cause: .you), SitPause(offset: 400, seconds: 60, cause: .interruption)])
        #expect(intervals == [
            DateInterval(start: start, duration: 100),
            DateInterval(start: start + 130, duration: 300),
            DateInterval(start: start + 490, duration: 200),
        ])
        #expect(intervals.reduce(0) { $0 + $1.duration } == 600)
    }

    @Test func aSitEndedWhilePausedEndsAtThePause() {
        let intervals = HealthSync.sittingIntervals(start: start, sitSeconds: 200,
                                                    pauses: [SitPause(offset: 200, seconds: 1_800, cause: .you)])
        #expect(intervals == [DateInterval(start: start, duration: 200)])
    }
}
