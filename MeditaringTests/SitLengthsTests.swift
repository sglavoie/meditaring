import Testing
@testable import Meditaring

struct SitLengthsTests {
    @Test func startsWithTheStandardLengths() {
        #expect(SitLengths().minutes == [3, 5, 10, 15])
        #expect(SitLengths().rawValue == "3,5,10,15")
    }

    @Test func roundTripsEditedLengths() {
        var lengths = SitLengths()
        lengths[0] = 7
        lengths[3] = 45
        #expect(lengths.rawValue == "7,5,10,45")
        #expect(SitLengths(rawValue: lengths.rawValue) == lengths)
    }

    @Test func keepsLengthsInRange() {
        var lengths = SitLengths()
        lengths[1] = 0
        lengths[2] = 999
        #expect(lengths.minutes == [3, 1, 599, 15])
    }

    @Test func labelsLengthsInHoursAndMinutes() {
        #expect(SitLengths.label(45) == "45 min")
        #expect(SitLengths.label(120) == "2 h")
        #expect(SitLengths.label(90) == "1 h 30")
    }

    @Test func rejectsMalformedStoredLengths() {
        #expect(SitLengths(rawValue: "3,5,10") == nil)
        #expect(SitLengths(rawValue: "3,5,10,0") == nil)
        #expect(SitLengths(rawValue: "a,b,c,d") == nil)
    }

    @Test func aChoiceResolvesToMinutes() {
        var lengths = SitLengths()
        lengths[2] = 12
        #expect(LengthChoice(slot: 2).minutes(lengths: lengths, custom: 25) == 12)
        #expect(LengthChoice(slot: 4) == .custom)
        #expect(LengthChoice(slot: 4).minutes(lengths: lengths, custom: 25) == 25)
        #expect(LengthChoice(slot: 9) == .custom)
    }

    @Test func migratesTheOldPerPracticeLength() {
        #expect(LengthChoice.migrating(minutes: nil) == (1, 20))
        #expect(LengthChoice.migrating(minutes: 10) == (2, 20))
        #expect(LengthChoice.migrating(minutes: 30) == (4, 30))
    }
}
