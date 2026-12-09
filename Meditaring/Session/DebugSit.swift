import Foundation

#if DEBUG
/// Sits a scripted sit without a finger on the glass, for staging screenshots and checking the
/// summary: MEDITARING_DEBUG_SIT="mood=1,12:return,25:return,open" answers the check-in with that
/// Mood (-3 to 3), marks a return at each time (seconds after the sit begins, each one after the
/// last), and opens the summary a moment after the bell instead of waiting for the phone to be
/// picked up. "8:discard" asks to discard the sit 8 seconds in, as Command-Delete would.
/// Pair it with MEDITARING_DEBUG_BEGIN to start the sit.
enum DebugSit {
    private static var items: [Substring] {
        (ProcessInfo.processInfo.environment["MEDITARING_DEBUG_SIT"] ?? "").split(separator: ",")
    }

    static var checkIn: Mood? {
        items.lazy.compactMap { item -> Mood? in
            guard item.hasPrefix("mood=") else { return nil }
            return Int(item.dropFirst(5)).flatMap(Mood.init(rawValue:))
        }.first
    }

    /// The wait before each return, from the one before.
    static var returns: [Double] {
        let times = items.compactMap { item -> Double? in
            let parts = item.split(separator: ":")
            guard parts.count == 2, parts[1] == "return" else { return nil }
            return Double(parts[0])
        }.sorted()
        return zip(times, [0] + times).map { $0 - $1 }
    }

    static var opensSummary: Bool { items.contains("open") }

    /// Seconds after the sit begins to ask to discard it, if the script says so.
    static var discardAt: Double? {
        items.lazy.compactMap { item -> Double? in
            let parts = item.split(separator: ":")
            guard parts.count == 2, parts[1] == "discard" else { return nil }
            return Double(parts[0])
        }.first
    }
}
#endif
