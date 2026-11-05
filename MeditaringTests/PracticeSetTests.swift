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
        #expect(practices.enabled == [.cyclicSigh, .bodyScan, .lovingKindness, .openAwareness])
    }

    @Test func keepsTheLastPracticeOn() {
        var practices = PracticeSet(rawValue: "natural,box,bodyScan,lovingKindness,openAwareness")!
        #expect(!practices.canDisable(.cyclicSigh))
        practices.set(.cyclicSigh, enabled: false)
        #expect(practices.enabled == [.cyclicSigh])
        // Stored data that hides everything shows everything instead.
        #expect(PracticeSet(rawValue: "natural,cyclicSigh,box,bodyScan,lovingKindness,openAwareness")?.enabled
            == SessionMode.allCases)
    }

    @Test func ignoresUnknownPractices() {
        #expect(PracticeSet(rawValue: "retired,box")?.enabled == SessionMode.allCases.filter { $0 != .box })
    }

    @Test func aHiddenPracticeOpensOnTheTreeOfAllPractice() {
        let practices = PracticeSet(rawValue: "box")!
        #expect(TreeScope(storageKey: "box", practices: practices) == .all)
        #expect(TreeScope(storageKey: "natural", practices: practices) == .mode(.natural))
        #expect(TreeScope.pages(for: practices) == [.all] + SessionMode.allCases.filter { $0 != .box }.map(TreeScope.mode))
    }

    @Test func boxBreathingComesLastByDefault() {
        #expect(PracticeSet().ordered.last == .box)
    }

    @Test func roundTripsACustomOrder() {
        var practices = PracticeSet()
        practices.move(fromOffsets: [5], toOffset: 0)
        practices.set(.natural, enabled: false)
        #expect(practices.ordered == [.box, .natural, .cyclicSigh, .bodyScan, .lovingKindness, .openAwareness])
        #expect(practices.rawValue == "natural;box,natural,cyclicSigh,bodyScan,lovingKindness,openAwareness")
        #expect(PracticeSet(rawValue: practices.rawValue) == practices)
        #expect(practices.enabled == [.box, .cyclicSigh, .bodyScan, .lovingKindness, .openAwareness])
        #expect(TreeScope.pages(for: practices).dropFirst().first == .mode(.box))
    }

    @Test func movesDownLikeAList() {
        var practices = PracticeSet()
        practices.move(fromOffsets: [0], toOffset: 3)
        #expect(practices.ordered == [.cyclicSigh, .bodyScan, .natural, .lovingKindness, .openAwareness, .box])
        practices.resetOrder()
        #expect(!practices.hasCustomOrder)
        #expect(practices.rawValue == "")
    }

    @Test func appendsPracticesTheStoredOrderDoesNotKnow() {
        let practices = PracticeSet(rawValue: "box;openAwareness,retired,natural,openAwareness")!
        #expect(practices.ordered == [.openAwareness, .natural, .cyclicSigh, .bodyScan, .lovingKindness, .box])
        #expect(practices.hidden == [.box])
    }
}
