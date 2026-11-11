import Foundation

/// A year of sitting, told once as it comes round: on the first look at the trees after each
/// anniversary of the first sit, the tree grows again from the pith to the day it turned a year
/// older, and a few lines say what the year held. Nothing to keep up and nothing lost by missing
/// it: a year noticed more than a month late is let go quietly.
struct YearOfRings: Equatable, Sendable {
    /// Which year: 1 for the first.
    var number: Int
    /// From this anniversary (or the first sit's day) up to, not including, the next.
    var start: Date
    var end: Date
    var sits: Int
    var days: Int
    var returns: Int
    var minutes: Double
    var longestMinutes: Double
    /// The practice given the most time, when more than one was sat.
    var favourite: SessionMode?
    /// The part of the day most sits began in: "morning", "evening".
    var partOfDay: String?
    /// The year's returns as a tune, played as its tree grows again: the year cut into
    /// `tuneSlices` stretches, each a note if it was sat in and a rest if it wasn't. A stretch whose
    /// sits held more returns each rings higher, so the tune climbs where more was noticed.
    /// Steps up the C pentatonic scale, 0 to 9.
    var tune: [Int?]

    /// How many stretches the year's tune is cut into: a fortnight each, near enough.
    static let tuneSlices = 26

    /// `@AppStorage` key for the last year told.
    static let celebratedKey = "yearsCelebrated"
    /// How long after an anniversary its year can still be told.
    static let gracePeriodDays = 30

    /// The anniversary that ends year `number`.
    static func anniversary(_ number: Int, of firstSit: Date, calendar: Calendar = .current) -> Date? {
        calendar.date(byAdding: .year, value: number, to: calendar.startOfDay(for: firstSit))
    }

    /// The years over by now: 0 before the first anniversary.
    static func yearsOver(since firstSit: Date, now: Date = .now, calendar: Calendar = .current) -> Int {
        var years = 0
        while let next = anniversary(years + 1, of: firstSit, calendar: calendar), next <= now { years += 1 }
        return years
    }

    /// The year to tell now, if any: the latest that's over, not told yet, and ended within the
    /// grace period. Older years nobody was there for are let go.
    static func due(firstSit: Date?, celebrated: Int, now: Date = .now, calendar: Calendar = .current) -> Int? {
        guard let firstSit else { return nil }
        let years = yearsOver(since: firstSit, now: now, calendar: calendar)
        guard years > celebrated, let ended = anniversary(years, of: firstSit, calendar: calendar),
              let deadline = calendar.date(byAdding: .day, value: gracePeriodDays, to: ended), now < deadline
        else { return nil }
        return years
    }

    /// What year `number` held, from every sit kept.
    init?(number: Int, records: [SitRecord], calendar: Calendar = .current) {
        guard number > 0, let first = records.map(\.date).min(),
              let start = number == 1 ? calendar.startOfDay(for: first) : Self.anniversary(number - 1, of: first, calendar: calendar),
              let end = Self.anniversary(number, of: first, calendar: calendar)
        else { return nil }
        let year = records.filter { $0.date >= start && $0.date < end }
        guard !year.isEmpty else { return nil }
        self.number = number
        self.start = start
        self.end = end
        sits = year.count
        days = Set(year.map { calendar.startOfDay(for: $0.date) }).count
        returns = year.reduce(0) { $0 + $1.returns }
        minutes = year.reduce(0) { $0 + $1.minutes }
        longestMinutes = year.map(\.minutes).max() ?? 0
        var byMode: [SessionMode: Double] = [:]
        var parts: [String: Int] = [:]
        for record in year {
            byMode[record.mode, default: 0] += record.minutes
            parts[DayLight.partOfDay(record.date, calendar: calendar), default: 0] += 1
        }
        favourite = byMode.count > 1 ? Self.most(byMode, name: \.rawValue) : nil
        partOfDay = Self.most(parts) { $0 }
        tune = Self.tune(of: year, from: start, to: end)
    }

    /// The tune of the sits between `start` and `end`. See `tune`.
    static func tune(of records: [SitRecord], from start: Date, to end: Date) -> [Int?] {
        let length = end.timeIntervalSince(start)
        guard length > 0 else { return [] }
        var sits = [Int](repeating: 0, count: tuneSlices)
        var returns = [Int](repeating: 0, count: tuneSlices)
        for record in records {
            let slice = min(tuneSlices - 1, max(0, Int(record.date.timeIntervalSince(start) / length * Double(tuneSlices))))
            sits[slice] += 1
            returns[slice] += record.returns
        }
        let rates = zip(sits, returns).map { sits, returns in sits > 0 ? Double(returns) / Double(sits) : nil }
        let sat = rates.compactMap { $0 }
        guard let low = sat.min(), let high = sat.max() else { return rates.map { _ in nil } }
        // All alike, the tune rocks gently between two notes rather than repeating one.
        guard high > low else { return rates.enumerated().map { $1 == nil ? nil : [2, 4][$0 % 2] } }
        return rates.map { rate in rate.map { Int((($0 - low) / (high - low) * 9).rounded()) } }
    }

    /// The key with the most, ties going to the first in order, so the answer never wavers.
    private static func most<Key, Value: Comparable>(_ totals: [Key: Value], name: (Key) -> String) -> Key? {
        totals.sorted { $0.value != $1.value ? $0.value > $1.value : name($0.key) < name($1.key) }.first?.key
    }

    /// "One year of rings", "Two years of rings": spelled out to ten, each a whole entry, and in
    /// digits after.
    var title: String {
        switch number {
        case 1: String(localized: "One year of rings", comment: "Home, a year's anniversary: the title over the tree, 1 year after the first sit")
        case 2: String(localized: "Two years of rings", comment: "Home, a year's anniversary: the title over the tree, 2 years after the first sit")
        case 3: String(localized: "Three years of rings", comment: "Home, a year's anniversary: the title over the tree, 3 years after the first sit")
        case 4: String(localized: "Four years of rings", comment: "Home, a year's anniversary: the title over the tree, 4 years after the first sit")
        case 5: String(localized: "Five years of rings", comment: "Home, a year's anniversary: the title over the tree, 5 years after the first sit")
        case 6: String(localized: "Six years of rings", comment: "Home, a year's anniversary: the title over the tree, 6 years after the first sit")
        case 7: String(localized: "Seven years of rings", comment: "Home, a year's anniversary: the title over the tree, 7 years after the first sit")
        case 8: String(localized: "Eight years of rings", comment: "Home, a year's anniversary: the title over the tree, 8 years after the first sit")
        case 9: String(localized: "Nine years of rings", comment: "Home, a year's anniversary: the title over the tree, 9 years after the first sit")
        case 10: String(localized: "Ten years of rings", comment: "Home, a year's anniversary: the title over the tree, 10 years after the first sit")
        default: String(localized: "\(number) years of rings", comment: "Home, a year's anniversary: the title over the tree, more than ten years after the first sit")
        }
    }

    /// The lines that come in one by one beneath the tree.
    var lines: [String] {
        var lines = [String(localized: "\(Format.count(sits, .sit)) on \(Format.count(days, .day))",
                            comment: "Home, a year's anniversary: one of the lines that come in beneath the tree: the year's sits and the days they were on, e.g. '4 sits on 3 days'"),
                     Format.practiceTime(minutes: minutes)]
        switch returns {
        case 0: break
        case 1: lines.append(String(localized: "You came back once", comment: "Home, a year's anniversary: one of the lines that come in beneath the tree: the year held one return"))
        default: lines.append(String(localized: "You came back \(returns) times", comment: "Home, a year's anniversary: one of the lines that come in beneath the tree: the year's returns, more than one"))
        }
        if let partOfDay = partOfDay.flatMap(DayLight.Part.init(rawValue:)) {
            lines.append(favourite.map { Self.mostOf($0, partOfDay) } ?? Self.mostOften(partOfDay))
        }
        if longestMinutes >= 1 {
            lines.append(String(localized: "The longest sit, \(Format.sitLength(seconds: longestMinutes * 60))",
                                comment: "Home, a year's anniversary: one of the lines that come in beneath the tree: the year's longest sit, e.g. 'The longest sit, 25 min'"))
        }
        return lines
    }

    private static func mostOften(_ part: DayLight.Part) -> String {
        switch part {
        case .morning: String(localized: "Most often in the morning", comment: "Home, a year's anniversary: one of the lines beneath the tree, the part of the day most sits began in")
        case .afternoon: String(localized: "Most often in the afternoon", comment: "Home, a year's anniversary: one of the lines beneath the tree, the part of the day most sits began in")
        case .evening: String(localized: "Most often in the evening", comment: "Home, a year's anniversary: one of the lines beneath the tree, the part of the day most sits began in")
        case .night: String(localized: "Most often in the night", comment: "Home, a year's anniversary: one of the lines beneath the tree, the part of the day most sits began in")
        }
    }

    private static func mostOf(_ mode: SessionMode, _ part: DayLight.Part) -> String {
        let practice = mode.titleInSentence
        return switch part {
        case .morning: String(localized: "Most of all \(practice), most often in the morning", comment: "Home, a year's anniversary: one of the lines beneath the tree, the practice sat longest (as named mid-sentence, 'cyclic sigh') and the part of the day most sits began in")
        case .afternoon: String(localized: "Most of all \(practice), most often in the afternoon", comment: "Home, a year's anniversary: one of the lines beneath the tree, the practice sat longest (as named mid-sentence, 'cyclic sigh') and the part of the day most sits began in")
        case .evening: String(localized: "Most of all \(practice), most often in the evening", comment: "Home, a year's anniversary: one of the lines beneath the tree, the practice sat longest (as named mid-sentence, 'cyclic sigh') and the part of the day most sits began in")
        case .night: String(localized: "Most of all \(practice), most often in the night", comment: "Home, a year's anniversary: one of the lines beneath the tree, the practice sat longest (as named mid-sentence, 'cyclic sigh') and the part of the day most sits began in")
        }
    }
}
