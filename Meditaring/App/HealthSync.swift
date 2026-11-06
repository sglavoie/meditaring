import Foundation
import HealthKit
import os

/// Saves sits to Apple Health as Mindful Minutes and, when asked, their mood ratings as State of
/// Mind, so they sit beside sleep and heart rate variability. Both are off until turned on in Settings.
///
/// Only the phone a sit was sat on saves it; Health syncs between devices on its own. Every
/// sample carries the sit's start, so undoing or deleting the sit takes its samples out again.
final class HealthSync: Sendable {
    static let shared = HealthSync()

    /// `@AppStorage` key for saving each sit as Mindful Minutes.
    static let mindfulKey = "health.mindfulMinutes"
    /// `@AppStorage` key for saving each mood rating as a State of Mind.
    static let stateOfMindKey = "health.stateOfMind"
    /// Metadata naming the sit a sample came from, by its start.
    private static let sitKey = "MeditaringSitStart"

    private let store = HKHealthStore()
    private static let log = Logger(subsystem: "com.sglavoie.meditaring", category: "health")

    static let mindfulType = HKCategoryType(.mindfulSession)
    static let stateOfMindType = HKSampleType.stateOfMindType()

    /// False on devices without Health, such as an iPad.
    static var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    /// Asks once for each kind; after that, only the Health app can change the answer.
    /// Throws when this build can't use Health at all (the dev variant has no entitlement).
    func requestAccess(stateOfMind: Bool) async throws {
        let types: Set<HKSampleType> = stateOfMind ? [Self.mindfulType, Self.stateOfMindType] : [Self.mindfulType]
        try await store.requestAuthorization(toShare: types, read: [])
    }

    func isAllowed(_ type: HKSampleType) -> Bool {
        store.authorizationStatus(for: type) == .sharingAuthorized
    }

    /// Whether the meditator was asked and said no, so the switch should point to the Health app.
    func isDenied(_ type: HKSampleType) -> Bool {
        store.authorizationStatus(for: type) == .sharingDenied
    }

    /// A sit just kept, or put back by redo: its time sat, and its ratings when there are any.
    func save(_ sit: SitSnapshot, defaults: UserDefaults = .standard) {
        var samples: [HKSample] = []
        let metadata = Self.metadata(for: sit.startedAt)
        if defaults.bool(forKey: Self.mindfulKey), isAllowed(Self.mindfulType) {
            samples += Self.sittingIntervals(start: sit.startedAt, sitSeconds: sit.sitSeconds, pauses: sit.pauses)
                .map { HKCategorySample(type: Self.mindfulType, value: HKCategoryValue.notApplicable.rawValue,
                                        start: $0.start, end: $0.end, metadata: metadata) }
        }
        if let before = Mood(stored: sit.moodBefore) {
            samples += stateOfMind(before, at: sit.startedAt, sitStart: sit.startedAt, defaults: defaults)
        }
        if let after = Mood(stored: sit.moodAfter) {
            samples += stateOfMind(after, at: Self.end(of: sit), sitStart: sit.startedAt, defaults: defaults)
        }
        write(samples)
    }

    /// The rating given after a sit, once its summary is closed and the rating is final.
    func saveMoodAfter(of sit: SitSnapshot, defaults: UserDefaults = .standard) {
        guard let after = Mood(stored: sit.moodAfter) else { return }
        write(stateOfMind(after, at: Self.end(of: sit), sitStart: sit.startedAt, defaults: defaults))
    }

    /// Takes out everything this app saved for the sit that began at `start`.
    func remove(sitStartedAt start: Date) {
        let predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
            HKQuery.predicateForObjects(from: .default()),
            HKQuery.predicateForObjects(withMetadataKey: Self.sitKey, allowedValues: [Self.sitID(start)]),
        ])
        for type in [Self.mindfulType, Self.stateOfMindType] where store.authorizationStatus(for: type) != .notDetermined {
            store.deleteObjects(of: type, predicate: predicate) { _, _, error in
                if let error { Self.log.error("Couldn't remove a sit from Health: \(error)") }
            }
        }
    }

    /// Takes out every sample this app ever saved, for starting over. Other apps' are left alone.
    func removeAll() {
        let predicate = NSCompoundPredicate(andPredicateWithSubpredicates: [
            HKQuery.predicateForObjects(from: .default()),
            HKQuery.predicateForObjects(withMetadataKey: Self.sitKey),
        ])
        for type in [Self.mindfulType, Self.stateOfMindType] where store.authorizationStatus(for: type) != .notDetermined {
            store.deleteObjects(of: type, predicate: predicate) { _, _, error in
                if let error { Self.log.error("Couldn't remove sits from Health: \(error)") }
            }
        }
    }

    private func stateOfMind(_ mood: Mood, at date: Date, sitStart: Date, defaults: UserDefaults) -> [HKSample] {
        guard defaults.bool(forKey: Self.stateOfMindKey), isAllowed(Self.stateOfMindType) else { return [] }
        return [HKStateOfMind(date: date, kind: .momentaryEmotion, valence: mood.valence, labels: [],
                              associations: [], metadata: Self.metadata(for: sitStart))]
    }

    private func write(_ samples: [HKSample]) {
        guard !samples.isEmpty else { return }
        store.save(samples) { _, error in
            if let error { Self.log.error("Couldn't save a sit to Health: \(error)") }
        }
    }

    private static func metadata(for start: Date) -> [String: Any] {
        [sitKey: sitID(start)]
    }

    private static func sitID(_ start: Date) -> String {
        String(start.timeIntervalSinceReferenceDate)
    }

    /// When the sit ended by the wall clock, pauses included.
    static func end(of sit: SitSnapshot) -> Date {
        sit.startedAt.addingTimeInterval(sit.sitSeconds + sit.pauses.reduce(0) { $0 + $1.seconds })
    }

    /// The stretches actually sat, by the wall clock: a pause splits the sit in two, so Health
    /// counts only the time spent sitting.
    static func sittingIntervals(start: Date, sitSeconds: Double, pauses: [SitPause]) -> [DateInterval] {
        var intervals: [DateInterval] = []
        var wall = start
        var sat = 0.0
        for pause in pauses.sorted(by: { $0.offset < $1.offset }) {
            let until = min(max(pause.offset, sat), sitSeconds)
            if until > sat { intervals.append(DateInterval(start: wall, duration: until - sat)) }
            wall += until - sat + max(0, pause.seconds)
            sat = until
        }
        if sitSeconds > sat { intervals.append(DateInterval(start: wall, duration: sitSeconds - sat)) }
        return intervals
    }
}
