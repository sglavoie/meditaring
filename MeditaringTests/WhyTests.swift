import Foundation
import SwiftData
import Testing
@testable import Meditaring

struct WhyTests {
    var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Toronto")!
        return calendar
    }

    func date(_ day: Int, _ hour: Int, _ minute: Int = 0, month: Int = 3) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute))!
    }

    @Test func keepsOneTidyLine() {
        #expect(Why.clean("  to meet\nmy days   gently \n") == "to meet my days gently")
        #expect(Why.clean(String(repeating: "a", count: 300)).count == Why.limit)
        #expect(Why.clean(" \n ").isEmpty)
    }

    @Test func aFirstLineIsAdded() {
        #expect(Why.change(writing: "to be kinder", current: nil, now: date(10, 9)) == .add)
        #expect(Why.change(writing: "   ", current: nil, now: date(10, 9)) == .none)
    }

    @Test func rewritingLaterKeepsTheEarlierLine() {
        let current = (text: "to be kinder", writtenAt: date(10, 7))
        #expect(Why.change(writing: "to sleep better", current: current, now: date(12, 9)) == .add)
        // Even the same day: a change of mind is kept, not corrected away.
        #expect(Why.change(writing: "to sleep better", current: current, now: date(10, 7, 10)) == .add)
        #expect(Why.change(writing: "to sleep better", current: current, now: date(10, 21)) == .add)
    }

    @Test func rewritingRightAwayCorrectsIt() {
        let current = (text: "to be kidner", writtenAt: date(10, 7))
        #expect(Why.change(writing: "to be kinder", current: current, now: date(10, 7, 2)) == .amend)
        #expect(Why.change(writing: "to be kinder", current: current, now: date(10, 7, 9)) == .amend)
        #expect(Why.change(writing: " to be kidner ", current: current, now: date(12, 9)) == .none)
    }

    @MainActor @Test func writingBuildsAJournal() throws {
        let container = try TestStore.container(for: WhyEntry.self)
        // The context doesn't keep its container alive, and Swift may let it go after its last use.
        defer { withExtendedLifetime(container) {} }
        let context = container.mainContext
        func entries() throws -> [WhyEntry] { try context.fetch(FetchDescriptor<WhyEntry>()) }
        Why.write("to be kidner", entries: try entries(), now: date(1, 8), context: context)
        Why.write("to be kinder", entries: try entries(), now: date(1, 8, 3), context: context)
        Why.write("to rest", entries: try entries(), now: date(1, 20), context: context)
        Why.write("to sleep better", entries: try entries(), now: date(5, 9), context: context)
        let all = try entries()
        #expect(all.count == 3)
        #expect(Why.current(all)?.text == "to sleep better")
        #expect(WhyJournal(all).lines.map(\.text) == ["to be kinder", "to rest", "to sleep better"])
    }

    @Test func clearingNeedsALineToClear() {
        #expect(Why.change(writing: " ", current: (text: "to rest", writtenAt: date(10, 7)), now: date(12, 9)) == .add)
        #expect(Why.change(writing: " ", current: (text: "to rest", writtenAt: date(10, 7)), now: date(10, 7, 2)) == .amend)
    }

    @MainActor @Test func clearingKeepsTheLineInTheJournal() throws {
        let container = try TestStore.container(for: WhyEntry.self)
        defer { withExtendedLifetime(container) {} }
        let context = container.mainContext
        func entries() throws -> [WhyEntry] { try context.fetch(FetchDescriptor<WhyEntry>()) }
        Why.write("to rest", entries: try entries(), now: date(1, 8), context: context)
        Why.write("", entries: try entries(), now: date(2, 8), context: context)
        #expect(Why.current(try entries()) == nil)
        #expect(Why.forSit(entries: try entries(), defaults: UserDefaults(suiteName: #function)!) == nil)
        #expect(WhyJournal(try entries()).lines.map(\.text) == ["to rest"])
        // Nothing left to clear.
        #expect(Why.write("", entries: try entries(), now: date(3, 8), context: context) == .none)
        Why.write("to rest", entries: try entries(), now: date(4, 8), context: context)
        #expect(Why.current(try entries())?.text == "to rest")
        // Cleared moments after writing, it's taken back, as for a typo.
        Why.write("", entries: try entries(), now: date(4, 8, 1), context: context)
        #expect(Why.current(try entries()) == nil)
        #expect(WhyJournal(try entries()).lines.map(\.text) == ["to rest"])
    }

    @Test func comesOnTheFirstSitAfterItsWritten() {
        #expect(Why.shows(writtenAt: date(10, 8), lastShownAt: nil, now: date(10, 9), calendar: calendar))
        // Shown for an older line; a new one comes at once.
        #expect(Why.shows(writtenAt: date(10, 8), lastShownAt: date(10, 7), now: date(10, 9), calendar: calendar))
    }

    @Test func neverTwiceInADayAndOnlyNowAndThen() {
        let shown = date(10, 7)
        #expect(!Why.shows(writtenAt: date(1, 8), lastShownAt: shown, now: date(10, 22), calendar: calendar))
        #expect(!Why.shows(writtenAt: date(1, 8), lastShownAt: shown, now: date(12, 9), calendar: calendar))
        let gap = Why.gap(after: shown, calendar: calendar)
        #expect(Why.gaps.contains(gap))
        #expect(!Why.shows(writtenAt: date(1, 8), lastShownAt: shown, now: date(10 + gap - 1, 23), calendar: calendar))
        #expect(Why.shows(writtenAt: date(1, 8), lastShownAt: shown, now: date(10 + gap, 6), calendar: calendar))
    }

    @Test func theGapVariesFromDayToDay() {
        let gaps = Set((1...28).map { Why.gap(after: date($0, 12), calendar: calendar) })
        #expect(gaps.count > 1)
        #expect(gaps.allSatisfy(Why.gaps.contains))
        // Stable through the day.
        #expect(Why.gap(after: date(4, 1), calendar: calendar) == Why.gap(after: date(4, 23), calendar: calendar))
    }

    @Test func stopsWhenTurnedOff() throws {
        let defaults = try #require(UserDefaults(suiteName: "WhyTests.\(UUID())"))
        let entries = [WhyEntry(text: "to be kinder", writtenAt: date(1, 8))]
        #expect(Why.forSit(entries: entries, now: date(2, 8), defaults: defaults) == "to be kinder")
        Why.shown(at: date(2, 8), defaults: defaults)
        #expect(Why.forSit(entries: entries, now: date(2, 9), defaults: defaults) == nil)
        defaults.set(false, forKey: Why.showsKey)
        #expect(Why.forSit(entries: entries, now: date(20, 9), defaults: defaults) == nil)
        #expect(Why.forSit(entries: [], now: date(20, 9), defaults: UserDefaults(suiteName: "WhyTests.\(UUID())")!) == nil)
    }

    @Test func exportsOldestFirstUnderEachDate() {
        let journal = WhyJournal(lines: [
            .init(writtenAt: date(6, 12, month: 11), text: "to sleep better"),
            .init(writtenAt: date(2, 12), text: "to be kinder"),
            .init(writtenAt: date(3, 12), text: ""),
        ])
        let text = journal.text(locale: Locale(identifier: "en_US"), timeZone: calendar.timeZone)
        #expect(text == """
        Why I meditate

        March 2, 2026
        to be kinder

        November 6, 2026
        to sleep better

        """)
    }
}
