import Foundation
import Testing
@testable import Meditaring

/// The few moments made to be felt: the sunset as a sit begins, the app's one key, the grain under
/// the slide, the hints told once, the year come round and the icon that follows the seasons.
struct MomentsTests {
    var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 9) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    func record(_ date: Date, minutes: Double = 10, returns: Int = 2, mode: SessionMode = .natural) -> SitRecord {
        SitRecord(date: date, seconds: minutes * 60, returns: returns, mode: mode, completed: true)
    }

    // MARK: Sunset

    @Test func theLightSinksWestwardWarmsAndGoesOut() {
        let noon = (x: 0.5, y: 0.18, warmth: 0.0)
        let up = Sunset.source(from: noon, by: 0)
        #expect(up.x == 0.5 && up.y == 0.18 && up.strength == 1)
        let half = Sunset.source(from: noon, by: 0.5)
        let down = Sunset.source(from: noon, by: 1)
        #expect(half.y > up.y && down.y > half.y && down.y > 1)
        #expect(down.x > 0.9 && down.warmth == 1 && down.strength == 0)
        #expect(half.warmth > 0.5)
        #expect(Sunset.dusk(0) == 0 && Sunset.dusk(1) > Sunset.dusk(0.5))
    }

    @Test func aRisingLightComesUpFromTheEast() {
        let low = Sunset.source(from: (x: 0.5, y: 0.2, warmth: 0), by: 1, rising: true)
        #expect(low.x < 0.1)
    }

    // MARK: One key

    @Test func everyTuneIsInCMajorPentatonic() {
        // C D E G A, in any octave: no F or B to rub against the closing bell's C.
        let pitchClasses: Set<Int> = [0, 2, 4, 7, 9]
        for frequency in ReturnChime.scale + [ReturnChime.tonic] {
            let semitones = Int((12 * log2(frequency / 261.63)).rounded())
            #expect(pitchClasses.contains(((semitones % 12) + 12) % 12), "\(frequency) Hz is outside C pentatonic")
        }
        #expect(ReturnChime.scale == ReturnChime.scale.sorted())
    }

    @Test func theHomeNoteIsSoftAndUnclipped() {
        let data = ReturnChime.homeNote()
        let peak = data.dropFirst(44).withUnsafeBytes { raw in
            raw.bindMemory(to: Int16.self).map { abs(Int($0)) }.max() ?? 0
        }
        #expect(peak > 1000 && peak < Int(Int16.max))
    }

    @Test func aTuneTakesAsLongAsItsRingTookToGrow() {
        #expect(ReturnChime.tuneSeconds(returns: 0) == 2.4)
        #expect(ReturnChime.tuneSeconds(returns: 100) == 4.5)
    }

    // MARK: Grain under the slide

    @Test func theGrainIsCrossedLineByLine() {
        #expect(SlideToBegin.grainLine(progress: 0) == 0)
        #expect(SlideToBegin.grainLine(progress: 0.099) == 0)
        #expect(SlideToBegin.grainLine(progress: 0.1) == 1)
        #expect(SlideToBegin.grainLine(progress: 1) == SlideToBegin.grainLines)
        #expect(SlideToBegin.grainLine(progress: 3) == SlideToBegin.grainLines)
        #expect(SlideToBegin.grainLine(progress: -1) == 0)
    }

    // MARK: Hints

    @Test func hintsComeAsTheSitsEarnThem() {
        let now = date(2026, 11, 7)
        #expect(TreeHint.next(sitsKept: 1, seen: [], lastShown: nil, now: now, calendar: calendar) == nil)
        #expect(TreeHint.next(sitsKept: 2, seen: [], lastShown: nil, now: now, calendar: calendar) == .tapRing)
        #expect(TreeHint.next(sitsKept: 5, seen: [.tapRing], lastShown: nil, now: now, calendar: calendar) == .replay)
        #expect(TreeHint.next(sitsKept: 4, seen: [.tapRing], lastShown: nil, now: now, calendar: calendar) == nil)
        #expect(TreeHint.next(sitsKept: 50, seen: [.tapRing, .replay], lastShown: nil, now: now, calendar: calendar) == .explore)
        #expect(TreeHint.next(sitsKept: 50, seen: Set(TreeHint.allCases), lastShown: nil, now: now, calendar: calendar) == nil)
    }

    @Test func aGestureFoundSkipsItsHint() {
        let now = date(2026, 11, 7)
        #expect(TreeHint.next(sitsKept: 50, seen: [.replay], lastShown: nil, now: now, calendar: calendar) == .tapRing)
        #expect(TreeHint.next(sitsKept: 50, seen: [.tapRing], lastShown: nil, now: now, calendar: calendar) == .replay)
    }

    @Test func noMoreThanOneHintADay() {
        let now = date(2026, 11, 7, hour: 20)
        #expect(TreeHint.next(sitsKept: 50, seen: [.tapRing], lastShown: date(2026, 11, 7, hour: 8),
                              now: now, calendar: calendar) == nil)
        #expect(TreeHint.next(sitsKept: 50, seen: [.tapRing], lastShown: date(2026, 11, 6, hour: 20),
                              now: now, calendar: calendar) == .replay)
    }

    @Test func hintsAreKeptAsAShortList() {
        let raw = TreeHint.encode([.explore, .tapRing])
        #expect(raw == "tapRing,explore")
        #expect(TreeHint.decode(raw) == [.tapRing, .explore])
        #expect(TreeHint.decode("") == [])
        #expect(TreeHint.decode("tapRing,nonsense") == [.tapRing])
    }

    // MARK: A year of rings

    @Test func aYearIsDueOnceItsAnniversaryHasCome() {
        let first = date(2025, 3, 14, hour: 18)
        #expect(YearOfRings.due(firstSit: nil, celebrated: 0, now: date(2026, 3, 20), calendar: calendar) == nil)
        #expect(YearOfRings.due(firstSit: first, celebrated: 0, now: date(2026, 3, 13), calendar: calendar) == nil)
        #expect(YearOfRings.due(firstSit: first, celebrated: 0, now: date(2026, 3, 14, hour: 0), calendar: calendar) == 1)
        #expect(YearOfRings.due(firstSit: first, celebrated: 1, now: date(2026, 3, 20), calendar: calendar) == nil)
    }

    @Test func aYearNoticedTooLateIsLetGo() {
        let first = date(2025, 3, 14)
        #expect(YearOfRings.due(firstSit: first, celebrated: 0, now: date(2026, 4, 12), calendar: calendar) == 1)
        #expect(YearOfRings.due(firstSit: first, celebrated: 0, now: date(2026, 4, 14), calendar: calendar) == nil)
        // Years gone by unseen don't pile up: only the latest is told.
        #expect(YearOfRings.due(firstSit: first, celebrated: 0, now: date(2028, 3, 20), calendar: calendar) == 3)
    }

    @Test func aYearSaysWhatItHeld() throws {
        let records = [
            record(date(2025, 3, 14, hour: 7), minutes: 10, returns: 3, mode: .cyclicSigh),
            record(date(2025, 3, 14, hour: 19), minutes: 5, returns: 1, mode: .natural),
            record(date(2025, 8, 2, hour: 8), minutes: 25, returns: 6, mode: .cyclicSigh),
            record(date(2026, 3, 13, hour: 9), minutes: 12, returns: 0, mode: .bodyScan),
            // Into the second year: not counted in the first.
            record(date(2026, 3, 14, hour: 9), minutes: 40, returns: 9, mode: .natural),
        ]
        let year = try #require(YearOfRings(number: 1, records: records, calendar: calendar))
        #expect(year.sits == 4 && year.days == 3 && year.returns == 10)
        #expect(year.minutes == 52 && year.longestMinutes == 25)
        #expect(year.favourite == .cyclicSigh)
        #expect(year.partOfDay == "morning")
        #expect(year.title == "One year of rings")
        #expect(year.lines.first == "4 sits on 3 days")
        #expect(year.lines.contains("You came back 10 times"))

        let second = try #require(YearOfRings(number: 2, records: records, calendar: calendar))
        #expect(second.sits == 1 && second.title == "Two years of rings")
        #expect(second.favourite == nil)
        #expect(YearOfRings(number: 3, records: records, calendar: calendar) == nil)
    }

    // MARK: Seasonal icon

    @Test func theIconFollowsTheSeasonsWhereThePhoneIs() {
        #expect(SeasonalIcon.quarter(of: date(2026, 4, 1), southern: false, calendar: calendar) == .spring)
        #expect(SeasonalIcon.quarter(of: date(2026, 7, 1), southern: false, calendar: calendar) == .summer)
        #expect(SeasonalIcon.quarter(of: date(2026, 11, 7), southern: false, calendar: calendar) == .autumn)
        #expect(SeasonalIcon.quarter(of: date(2026, 1, 7), southern: false, calendar: calendar) == .winter)
        #expect(SeasonalIcon.quarter(of: date(2026, 12, 1), southern: false, calendar: calendar) == .winter)
        #expect(SeasonalIcon.quarter(of: date(2026, 11, 7), southern: true, calendar: calendar) == .spring)
        #expect(SeasonalIcon.quarter(of: date(2026, 1, 7), southern: true, calendar: calendar) == .summer)
        #expect(SeasonalIcon.Quarter.autumn.iconName == "AppIcon-Autumn")
        #expect(SeasonalIcon.iconName(following: false) == nil)
    }
}
