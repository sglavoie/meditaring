import Foundation
import SwiftData
import Testing
@testable import Meditaring

@MainActor
struct StartOverTests {
    let container: ModelContainer
    let defaults: UserDefaults

    init() throws {
        container = try ModelContainer(for: Sit.self, WhyEntry.self,
                                       configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        defaults = UserDefaults(suiteName: "StartOverTests.\(UUID().uuidString)")!
        let context = container.mainContext
        for day in 0..<3 {
            context.insert(Sit(startedAt: Date(timeIntervalSince1970: Double(day) * 86_400),
                               plannedSeconds: 300, mode: .cyclicSigh, timing: nil))
        }
        context.insert(WhyEntry(text: "to be kinder", writtenAt: .now))
        try context.save()
        defaults.set(1_000.0, forKey: StartingPlan.startedKey)
        defaults.set(true, forKey: StartingPlan.introSeenKey)
        defaults.set(Date.now, forKey: Why.lastShownKey)
        defaults.set(true, forKey: SessionController.hapticsOnlyKey)
    }

    @Test func erasesEverySitAndTheProgressButKeepsSettings() throws {
        let context = container.mainContext
        try StartOver.erase(reasons: false, context: context, defaults: defaults)
        #expect(try context.fetchCount(FetchDescriptor<Sit>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<WhyEntry>()) == 1)
        for key in StartOver.progressKeys {
            #expect(defaults.object(forKey: key) == nil)
        }
        #expect(defaults.bool(forKey: SessionController.hapticsOnlyKey))
    }

    @Test func erasesTheReasonsOnlyWhenAsked() throws {
        let context = container.mainContext
        try StartOver.erase(reasons: true, context: context, defaults: defaults)
        #expect(try context.fetchCount(FetchDescriptor<Sit>()) == 0)
        #expect(try context.fetchCount(FetchDescriptor<WhyEntry>()) == 0)
    }
}
