import Testing
@testable import Meditaring

struct PracticeSetTests {
    @Test func everyPracticeIsOnByDefault() {
        #expect(PracticeSet().enabled == SessionMode.allCases)
        #expect(PracticeSet().rawValue == "")
    }

    @Test func roundTripsTheHiddenPractices() {
        var practices = PracticeSet()
        practices.set(.box, enabled: false)
        practices.set(.natural, enabled: false)
        #expect(practices.rawValue == "natural,box")
        #expect(PracticeSet(rawValue: practices.rawValue) == practices)
        #expect(practices.enabled == [.cyclicSigh])
    }

    @Test func keepsTheLastPracticeOn() {
        var practices = PracticeSet()
        practices.set(.box, enabled: false)
        practices.set(.natural, enabled: false)
        #expect(!practices.canDisable(.cyclicSigh))
        practices.set(.cyclicSigh, enabled: false)
        #expect(practices.enabled == [.cyclicSigh])
        // Stored data that hides everything shows everything instead.
        #expect(PracticeSet(rawValue: "natural,cyclicSigh,box")?.enabled == SessionMode.allCases)
    }

    @Test func ignoresUnknownPractices() {
        #expect(PracticeSet(rawValue: "retired,box")?.enabled == [.natural, .cyclicSigh])
    }

    @Test func aHiddenPracticeOpensOnTheTreeOfAllPractice() {
        let practices = PracticeSet(rawValue: "box")!
        #expect(TreeScope(storageKey: "box", practices: practices) == .all)
        #expect(TreeScope(storageKey: "natural", practices: practices) == .mode(.natural))
        #expect(TreeScope.pages(for: practices) == [.all, .mode(.natural), .mode(.cyclicSigh)])
    }
}
