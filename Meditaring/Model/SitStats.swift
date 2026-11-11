import Foundation

/// The stretch of time the stats look at, ending today.
enum StatsPeriod: String, CaseIterable, Identifiable, Sendable {
    case week
    case month
    case year
    case all

    var id: String { rawValue }

    var title: String {
        switch self {
        case .week: String(localized: "7 days", comment: "Stats, period picker: the last 7 days")
        case .month: String(localized: "30 days", comment: "Stats, period picker: the last 30 days")
        case .year: String(localized: "Year", comment: "Stats, period picker: the last 365 days")
        case .all: String(localized: "All time", comment: "Stats, period picker: every sit")
        }
    }

    /// The first moment counted: the start of the day 6, 29 or 364 days before today,
    /// so the period always covers whole days including today. Nil counts every sit.
    func start(now: Date, calendar: Calendar) -> Date? {
        let days: Int
        switch self {
        case .week: days = 7
        case .month: days = 30
        case .year: days = 365
        case .all: return nil
        }
        return calendar.date(byAdding: .day, value: -(days - 1), to: calendar.startOfDay(for: now))
    }
}

/// What the stats need from one sit, held apart from the store so they can be worked out and tested.
struct SitRecord: Sendable, Equatable {
    var date: Date
    var seconds: Double
    var returns: Int
    var mode: SessionMode
    /// Reached the bell.
    var completed: Bool
    var extraSeconds: Double = 0
    var pauses: Int = 0
    var pauseSeconds: Double = 0
    var moodBefore: Int?
    var moodAfter: Int?

    var minutes: Double { seconds / 60 }
}

extension Sit {
    var record: SitRecord {
        let pauses = self.pauses
        return SitRecord(date: startedAt, seconds: sitSeconds, returns: catchOffsets.count, mode: mode,
                         completed: completed, extraSeconds: extraSeconds, pauses: pauses.count,
                         pauseSeconds: pauses.reduce(0) { $0 + $1.seconds },
                         moodBefore: Mood(stored: moodBefore)?.rawValue, moodAfter: Mood(stored: moodAfter)?.rawValue)
    }
}

/// How a meditator's own ratings moved over the sits rated both before and after.
/// A sit rated only once says nothing about change, so it's left out.
struct MoodChange: Sendable, Equatable {
    var sits = 0
    private var beforeTotal = 0
    private var afterTotal = 0

    var averageBefore: Double { sits > 0 ? Double(beforeTotal) / Double(sits) : 0 }
    var averageAfter: Double { sits > 0 ? Double(afterTotal) / Double(sits) : 0 }
    /// In steps of the seven-point scale: +1 is one step more pleasant after than before.
    var averageChange: Double { averageAfter - averageBefore }

    mutating func add(_ record: SitRecord) {
        guard let before = record.moodBefore, let after = record.moodAfter else { return }
        sits += 1
        beforeTotal += before
        afterTotal += after
    }
}

/// When in the day a sit began.
enum DayPart: String, CaseIterable, Identifiable, Sendable {
    case morning
    case afternoon
    case evening
    case night

    var id: String { rawValue }

    var title: String {
        switch self {
        case .morning: String(localized: "Morning", comment: "Stats, 'When you sit': sits begun 5–12")
        case .afternoon: String(localized: "Afternoon", comment: "Stats, 'When you sit': sits begun 12–17")
        case .evening: String(localized: "Evening", comment: "Stats, 'When you sit': sits begun 17–22")
        case .night: String(localized: "Night", comment: "Stats, 'When you sit': sits begun 22–5")
        }
    }

    /// Morning 5–12, afternoon 12–17, evening 17–22, night the rest.
    init(hour: Int) {
        switch hour {
        case 5..<12: self = .morning
        case 12..<17: self = .afternoon
        case 17..<22: self = .evening
        default: self = .night
        }
    }
}

/// Everything the stats screen shows for one practice over one period.
struct SitStats: Sendable, Equatable {
    /// How the chart groups its bars.
    enum BucketSize: Sendable, Equatable {
        case day, week, month, year

        var component: Calendar.Component {
            switch self {
            case .day: .day
            case .week: .weekOfYear
            case .month: .month
            case .year: .year
            }
        }
    }

    /// One bar of the chart: the minutes each practice sat in it.
    struct Bucket: Sendable, Equatable, Identifiable {
        var start: Date
        var minutes: [SessionMode: Double] = [:]
        var id: Date { start }
        var total: Double { minutes.values.reduce(0, +) }
    }

    struct ModeShare: Sendable, Equatable, Identifiable {
        var mode: SessionMode
        var sits = 0
        var minutes = 0.0
        var returns = 0
        var mood = MoodChange()
        var id: SessionMode { mode }
    }

    var sits = 0
    var minutes = 0.0
    var returns = 0
    var longestSeconds = 0.0
    var completedSits = 0
    var extraMinutes = 0.0
    var pauses = 0
    var daysSat = 0
    /// Days in the period, from its start (or the first sit, for all time) to today.
    var daysInPeriod = 0
    /// Consecutive days with a sit, ending today or yesterday. Counts every sit of the practice,
    /// whatever the period, since a streak is about now.
    var currentStreak = 0
    /// The longest run of consecutive days within the period.
    var longestStreak = 0
    var bucketSize = BucketSize.day
    var buckets: [Bucket] = []
    /// Practices in the order they were first sat in the period.
    var byMode: [ModeShare] = []
    var byDayPart: [DayPart: Int] = [:]
    var mood = MoodChange()

    var averageMinutes: Double { sits > 0 ? minutes / Double(sits) : 0 }
    /// Returns per ten minutes of sitting, which reads better than per minute.
    var returnsPerTenMinutes: Double { minutes > 0 ? Double(returns) / minutes * 10 : 0 }
    var completedShare: Double { sits > 0 ? Double(completedSits) / Double(sits) : 0 }

    /// Only sits that grew a ring count. `mode` nil counts every practice.
    init(records: [SitRecord], period: StatsPeriod, mode: SessionMode?, now: Date = .now,
         calendar: Calendar = .current) {
        let practice = records
            .filter { $0.seconds >= Sit.minimumSeconds && (mode == nil || $0.mode == mode) }
            .sorted { $0.date < $1.date }
        let start = period.start(now: now, calendar: calendar)
        let inPeriod = practice.filter { start == nil || $0.date >= start! }
        let today = calendar.startOfDay(for: now)

        var modeOrder: [SessionMode] = []
        var modeShares: [SessionMode: ModeShare] = [:]
        for record in inPeriod {
            sits += 1
            minutes += record.minutes
            returns += record.returns
            longestSeconds = max(longestSeconds, record.seconds)
            if record.completed { completedSits += 1 }
            extraMinutes += record.extraSeconds / 60
            pauses += record.pauses
            byDayPart[DayPart(hour: calendar.component(.hour, from: record.date)), default: 0] += 1
            if modeShares[record.mode] == nil {
                modeOrder.append(record.mode)
                modeShares[record.mode] = ModeShare(mode: record.mode)
            }
            modeShares[record.mode]?.sits += 1
            modeShares[record.mode]?.minutes += record.minutes
            modeShares[record.mode]?.returns += record.returns
            modeShares[record.mode]?.mood.add(record)
            mood.add(record)
        }
        byMode = modeOrder.compactMap { modeShares[$0] }

        let periodDays = Self.days(of: inPeriod, calendar: calendar)
        daysSat = periodDays.count
        longestStreak = Self.longestRun(periodDays, calendar: calendar)
        currentStreak = Self.run(endingAtOrBefore: today, in: Self.days(of: practice, calendar: calendar),
                                 calendar: calendar)

        let firstDay = start ?? inPeriod.first.map { calendar.startOfDay(for: $0.date) }
        if let firstDay {
            daysInPeriod = (calendar.dateComponents([.day], from: firstDay, to: today).day ?? 0) + 1
            bucketSize = Self.bucketSize(for: period, days: daysInPeriod)
            buckets = Self.buckets(of: inPeriod, from: firstDay, to: today, size: bucketSize, calendar: calendar)
        }
    }

    private static func days(of records: [SitRecord], calendar: Calendar) -> Set<Date> {
        Set(records.map { calendar.startOfDay(for: $0.date) })
    }

    private static func longestRun(_ days: Set<Date>, calendar: Calendar) -> Int {
        var longest = 0
        for day in days {
            // Only count from the first day of each run.
            guard let before = calendar.date(byAdding: .day, value: -1, to: day), !days.contains(before) else { continue }
            var length = 1
            var next = day
            while let following = calendar.date(byAdding: .day, value: 1, to: next), days.contains(following) {
                length += 1
                next = following
            }
            longest = max(longest, length)
        }
        return longest
    }

    /// A streak still counts until a whole day goes by without a sit, so it starts from
    /// today if there's a sit today, from yesterday otherwise.
    private static func run(endingAtOrBefore today: Date, in days: Set<Date>, calendar: Calendar) -> Int {
        var day = today
        if !days.contains(day) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: today) else { return 0 }
            day = yesterday
        }
        var length = 0
        while days.contains(day) {
            length += 1
            guard let before = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = before
        }
        return length
    }

    /// Daily bars up to a month, monthly up to three years, yearly beyond.
    static func bucketSize(for period: StatsPeriod, days: Int) -> BucketSize {
        switch period {
        case .week, .month: .day
        case .year: .month
        case .all: days <= 31 ? .day : days <= 120 ? .week : days <= 3 * 365 ? .month : .year
        }
    }

    /// Every bucket from the first to today, empty ones included, so gaps show on the chart.
    private static func buckets(of records: [SitRecord], from first: Date, to today: Date, size: BucketSize,
                                calendar: Calendar) -> [Bucket] {
        func bucketStart(_ date: Date) -> Date {
            calendar.dateInterval(of: size.component, for: date)?.start ?? calendar.startOfDay(for: date)
        }
        var buckets: [Bucket] = []
        var cursor = bucketStart(first)
        let last = bucketStart(today)
        while cursor <= last {
            buckets.append(Bucket(start: cursor))
            guard let next = calendar.date(byAdding: size.component, value: 1, to: cursor) else { break }
            cursor = next
        }
        var index: [Date: Int] = [:]
        for (i, bucket) in buckets.enumerated() { index[bucket.start] = i }
        for record in records {
            guard let i = index[bucketStart(record.date)] else { continue }
            buckets[i].minutes[record.mode, default: 0] += record.minutes
        }
        return buckets
    }
}
