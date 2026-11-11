import Foundation
import Testing
@testable import Meditaring

struct WowDetailsTests {
    var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    func date(_ month: Int, _ day: Int, hour: Int, minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute))!
    }

    // MARK: Day light

    @Test func lateEveningAndSmallHoursAreNight() {
        #expect(DayLight.isNight(date(11, 6, hour: 23), southern: false, calendar: calendar))
        #expect(DayLight.isNight(date(11, 6, hour: 4), southern: false, calendar: calendar))
        #expect(!DayLight.isNight(date(11, 6, hour: 13), southern: false, calendar: calendar))
    }

    @Test func summerEveningsStayLightLonger() {
        #expect(!DayLight.isNight(date(6, 21, hour: 20, minute: 30), southern: false, calendar: calendar))
        #expect(DayLight.isNight(date(12, 21, hour: 20, minute: 30), southern: false, calendar: calendar))
        #expect(!DayLight.isNight(date(12, 21, hour: 20, minute: 30), southern: true, calendar: calendar))
    }

    @Test func theLightCrossesFromEastToWest() {
        let morning = DayLight.source(at: date(3, 21, hour: 8), southern: false, calendar: calendar)
        let noon = DayLight.source(at: date(3, 21, hour: 12, minute: 30), southern: false, calendar: calendar)
        let evening = DayLight.source(at: date(3, 21, hour: 17), southern: false, calendar: calendar)
        #expect(morning.x < noon.x && noon.x < evening.x)
        // Higher in the sky (nearer the top) at noon, and whiter.
        #expect(noon.y < morning.y && noon.y < evening.y)
        #expect(noon.warmth < 0.1 && morning.warmth > 0.3 && evening.warmth > 0.3)
    }

    @Test func ringsAreNamedForTheirMonthAndTimeOfDay() {
        let locale = Locale(identifier: "en_US")
        #expect(DayLight.ringName(date(11, 6, hour: 19), calendar: calendar, locale: locale) == "A November evening ring")
        #expect(DayLight.ringName(date(4, 2, hour: 7), calendar: calendar, locale: locale) == "An April morning ring")
        #expect(DayLight.ringName(date(8, 2, hour: 14), calendar: calendar, locale: locale) == "An August afternoon ring")
        #expect(DayLight.ringName(date(1, 2, hour: 23), calendar: calendar, locale: locale) == "A January night ring")
    }

    @Test func ringsAreNamedForTheMonthOfTheirOwnCalendar() {
        let locale = Locale(identifier: "en_US")
        let noon = ISO8601DateFormatter().date(from: "2026-11-11T12:00:00Z")!
        for (id, month) in [(Calendar.Identifier.hebrew, "Kislev"), (.islamic, "Jumada II")] {
            var other = Calendar(identifier: id)
            other.timeZone = TimeZone(secondsFromGMT: 0)!
            #expect(DayLight.ringName(noon, calendar: other, locale: locale) == "An afternoon ring in \(month)")
        }
        var japanese = Calendar(identifier: .japanese)
        japanese.timeZone = TimeZone(secondsFromGMT: 0)!
        #expect(DayLight.ringName(noon, calendar: japanese, locale: locale) == "A November afternoon ring")
    }

    // MARK: Carved words

    @Test func aCarvedWordIsOneTrimmedShortLine() {
        #expect(SessionController.carvable("  rain on\nthe window  ") == "rain on the window")
        #expect(SessionController.carvable("   ") == "")
        #expect(SessionController.carvable(String(repeating: "a", count: 200)).count == SessionController.carvedLimit)
    }

    @Test func aCarvedWordIsKeptWithItsSitAndShownOnItsRing() {
        let sit = Sit(startedAt: date(11, 6, hour: 8), plannedSeconds: 300, mode: .natural, timing: nil)
        sit.sitSeconds = 300
        sit.note = "restless"
        #expect(sit.snapshot.makeSit().note == "restless")
        let rings = RingLayout.rings(for: [sit.ringSource(group: nil)], now: date(11, 6, hour: 9), calendar: calendar)
        #expect(rings.last?.note == "restless")
        #expect(rings.last?.describe(calendar: calendar).hasSuffix("\u{201C}restless\u{201D}") == true)
    }

    // MARK: Breath light

    @Test func theBreathLightRisesOnTheInhaleAndEbbsOnTheExhale() {
        func level(_ phase: BreathPhase, _ progress: Double, topsUp: Bool = false) -> Double {
            BreathLight.level(BreathMoment(phase: phase, cycleIndex: 0, progress: progress), topsUp: topsUp)
        }
        #expect(level(.inhale, 0) == 0 && level(.inhale, 1) == 1)
        #expect(level(.inhale, 1, topsUp: true) == 0.8 && level(.topUp, 1, topsUp: true) == 1)
        #expect(level(.holdIn, 0.5) == 1 && level(.holdOut, 0.5) == 0)
        #expect(level(.exhale, 0) == 1 && level(.exhale, 1) == 0)
        #expect(level(.exhale, 0.25) > level(.exhale, 0.75))
        #expect(level(.open, 0.5) == 0)
    }

    // MARK: Return chime

    @Test func eachNoteIsABriefSoundWithoutClipping() {
        let data = ReturnChime.note(frequency: 440, seconds: 0.5)
        // A 44-byte header, then two bytes a sample.
        #expect(data.count == 44 + Int(0.5 * 44_100) * 2)
        let peak = data.dropFirst(44).withUnsafeBytes { raw in
            raw.bindMemory(to: Int16.self).map { abs(Int($0)) }.max() ?? 0
        }
        #expect(peak > 1000 && peak < Int(Int16.max))
    }
}
