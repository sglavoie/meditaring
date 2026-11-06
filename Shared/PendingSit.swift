import Foundation

/// A sit asked for from outside the app: Siri, Shortcuts, the Action button or Control Center.
/// The intent leaves the request here and the app, opened by it, picks it up and begins.
enum PendingSit {
    struct Request: Codable, Equatable, Sendable {
        /// A `SessionMode` raw value; nil for the practice on screen, or the one sat last.
        var practice: String?
        /// Nil for the length that practice has chosen.
        var minutes: Int?
        var at: Date
    }

    static let key = "pendingSit"
    /// Posted when the request was made inside the app's own process, so it begins at once.
    static let requested = Notification.Name("pendingSitRequested")
    /// A request older than this is stale: the app was opened some other way much later.
    static let freshSeconds = 120.0

    static func request(practice: String?, minutes: Int?, at now: Date = .now,
                        defaults: UserDefaults = AppGroup.defaults) {
        let request = Request(practice: practice, minutes: minutes, at: now)
        defaults.set(try? JSONEncoder().encode(request), forKey: key)
        NotificationCenter.default.post(name: requested, object: nil)
    }

    /// The waiting request, if it's fresh, and forgets it either way.
    static func take(now: Date = .now, defaults: UserDefaults = AppGroup.defaults) -> Request? {
        guard let data = defaults.data(forKey: key) else { return nil }
        defaults.removeObject(forKey: key)
        guard let request = try? JSONDecoder().decode(Request.self, from: data),
              now.timeIntervalSince(request.at) < freshSeconds, request.at <= now.addingTimeInterval(5)
        else { return nil }
        return request
    }
}
