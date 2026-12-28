import Foundation

/// The few calls `SettingsSync` makes on iCloud's key-value store, so tests can hand it one kept
/// in memory.
protocol SettingsCloud: AnyObject {
    func object(forKey key: String) -> Any?
    func set(_ value: Any?, forKey key: String)
    func removeObject(forKey key: String)
    @discardableResult func synchronize() -> Bool
}

extension NSUbiquitousKeyValueStore: SettingsCloud {}

/// Carries the meditator's choices about how sits play to each iPhone signed in to the same
/// iCloud, through `NSUbiquitousKeyValueStore`: last change wins, nothing is merged. Only the keys
/// in `syncedKeys` go. The reminder, Apple Health, anything tied to this phone's headphones or
/// permissions, and the screens' own state stay on each phone (`docs/data.md` lists them all).
///
/// A change made here is written through to iCloud; one from another phone is written into
/// `UserDefaults`, so every `@AppStorage` view shows it. On the first launch with sync, a value
/// already in iCloud wins over a default, but one this phone set itself is uploaded instead, and so
/// is one set here before iCloud's first download finishes, even across launches: iCloud's
/// initial-sync answers say that download is still going and drop writes, so they don't end it.
/// Once a key has gone through iCloud, finding it gone there at launch means another phone removed
/// it (a reset, say), so it's removed here too rather than sent up again. Until that download ends,
/// a choice sent up only counts as gone through once iCloud is seen holding it, since the write may
/// have been dropped.
final class SettingsSync: @unchecked Sendable {
    /// Every key that follows the meditator, per practice and per tree where it's kept that way.
    static let syncedKeys: [String] = {
        var keys = [
            PracticeSet.storageKey,
            SitLengths.storageKey,
            BoxTiming.storageKey,
            SighTiming.storageKey,
            BreathCounting.storageKey,
            FocusParts.storageKey,
            ScanPattern.storageKey,
            SweepMinutes.storageKey,
            ReturnSound.storageKey,
            SitCues.hapticsOnlyKey,
            SitCues.soundOnlyKey,
            BreathTones.storageKey,
            BreathLight.key,
            SessionController.keepSittingKey,
            Mood.ratingsKey,
            LaunchSound.key,
            SitTextBrightness.showHintKey,
            SitTextBrightness.dimKey,
            SitTextBrightness.levelKey,
            Why.showsKey,
        ]
        for mode in SessionMode.allCases {
            keys += [
                FocusCue.storageKey(mode),
                SessionController.speaksFocusesKey(mode),
                SessionController.voiceVolumeKey(mode),
                SessionController.remindsToAllowKey(mode),
                SessionController.minuteBellKey(mode),
                MinuteBell.storageKey(mode),
                BackgroundSound.storageKey(mode),
                BreathSound.storageKey(mode),
                BreathSound.volumeKey(mode),
            ]
            if SitWords.standard(mode) != nil { keys.append(SitWords.storageKey(mode)) }
            if mode.offersMettaClose { keys.append(MettaClose.storageKey(mode)) }
            if mode.pattern() != nil { keys.append(GuidedStart.storageKey(mode)) }
        }
        for scope in ["all"] + SessionMode.allCases.map(\.rawValue) {
            keys += [LengthChoice.storageKey(scope), LengthChoice.customKey(scope)]
        }
        return keys
    }()

    /// Kept on this phone: whether sync has run here before, so the first-launch rule runs once.
    static let startedKey = "settingsSync.started"
    /// Kept on this phone: the synced keys it set itself and still has to send up until iCloud's
    /// first download finishes, kept until then even across launches.
    static let pendingKey = "settingsSync.pending"
    /// Kept on this phone: set from the first launch with sync until iCloud's first download
    /// finishes, which only a server change confirms.
    static let awaitingKey = "settingsSync.awaitingServer"
    /// Kept on this phone: set once iCloud has answered at all (an initial-sync notice), so on a
    /// later launch a pending key missing from iCloud reads as removed by another phone.
    static let answeredKey = "settingsSync.firstAnswered"
    /// Kept on this phone: the synced keys whose value has come down from iCloud, or gone up to it
    /// and stuck (seen there, or sent once the first download is over), so one missing there later
    /// reads as removed by another phone, not as never sent.
    static let mirroredKey = "settingsSync.mirrored"

    private let defaults: UserDefaults
    private let cloud: SettingsCloud
    private let keys: [String]
    /// Recursive: writing into `UserDefaults` posts `didChangeNotification` on the same thread.
    private let lock = NSRecursiveLock()
    /// Set while this writes into `UserDefaults` itself, so the change isn't taken for the meditator's.
    private var applying = false
    /// What each synced key held when last mirrored, to tell which ones a change touched.
    private var known: [String: Any] = [:]
    /// Keys this phone set itself before iCloud's first download finished. iCloud drops what is
    /// written meanwhile, so these go up again at each initial-sync notice and launch until a
    /// server change ends it; mirrored in `pendingKey` to outlast a relaunch.
    private var ownBeforeSync: Set<String> = []
    /// Keys whose value has passed through iCloud; mirrored in `mirroredKey`.
    private var mirrored: Set<String> = []
    private var observers: [NSObjectProtocol] = []

    init(defaults: UserDefaults = .standard, cloud: SettingsCloud = NSUbiquitousKeyValueStore.default,
         keys: [String] = SettingsSync.syncedKeys) {
        self.defaults = defaults
        self.cloud = cloud
        self.keys = keys
    }

    deinit { stop() }

    /// The one sync the app runs, started at launch in builds with iCloud.
    nonisolated(unsafe) private static var shared: SettingsSync?

    static func startShared() {
        guard shared == nil else { return }
        let sync = SettingsSync()
        sync.start()
        shared = sync
    }

    /// Reconciles this phone with iCloud, then follows changes both ways.
    func start() {
        guard observers.isEmpty else { return }
        cloud.synchronize()
        reconcile()
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: UserDefaults.didChangeNotification,
                                            object: defaults, queue: nil) { [weak self] _ in
            self?.localChanged()
        })
        if let store = cloud as? NSUbiquitousKeyValueStore {
            observers.append(center.addObserver(
                forName: NSUbiquitousKeyValueStore.didChangeExternallyNotification,
                object: store, queue: nil) { [weak self] note in
                    let info = note.userInfo
                    self?.cloudChanged(
                        keys: info?[NSUbiquitousKeyValueStoreChangedKeysKey] as? [String],
                        reason: info?[NSUbiquitousKeyValueStoreChangeReasonKey] as? Int)
                })
        }
    }

    func stop() {
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
    }

    /// At launch: a value in iCloud wins, except one this phone set itself before iCloud's first
    /// download finished (on its first launch with sync, or since), which goes up instead. A value
    /// only this phone has goes up, unless it went through iCloud before and iCloud has answered
    /// since: then another phone removed it, and it's removed here too.
    func reconcile() {
        lock.lock(); defer { lock.unlock() }
        applying = true; defer { applying = false }
        let first = !defaults.bool(forKey: Self.startedKey)
        let awaiting = first || defaults.bool(forKey: Self.awaitingKey)
        // A key missing from iCloud is trusted as removed once iCloud has answered at least once.
        let trustsMissing = !first && (!awaiting || defaults.bool(forKey: Self.answeredKey))
        ownBeforeSync = first ? [] : Set(defaults.stringArray(forKey: Self.pendingKey) ?? [])
        mirrored = first ? [] : Set(defaults.stringArray(forKey: Self.mirroredKey) ?? [])
        for key in keys {
            let local = defaults.object(forKey: key)
            if first, local != nil { ownBeforeSync.insert(key) }
            if ownBeforeSync.contains(key), local != nil, trustsMissing, mirrored.contains(key),
               cloud.object(forKey: key) == nil {
                // Sent up and answered, then gone from iCloud while closed: another phone removed it.
                ownBeforeSync.remove(key)
                write(nil, forKey: key)
            } else if ownBeforeSync.contains(key) {
                // Still pending, so iCloud may have dropped it: it has gone through only if it's there.
                if local != nil, Self.same(cloud.object(forKey: key), local) { mirrored.insert(key) }
                upload(local, forKey: key)
            } else if let remote = cloud.object(forKey: key) {
                write(remote, forKey: key)
                mirrored.insert(key)
            } else if local != nil, trustsMissing, mirrored.contains(key) {
                // Gone from iCloud since this phone last saw it there: another phone removed it.
                write(nil, forKey: key)
            } else if let local {
                cloud.set(local, forKey: key)
                mirrored.insert(key)
            }
            known[key] = defaults.object(forKey: key)
        }
        // Set after the loop and outside `keys`, so they never reach iCloud themselves.
        if first {
            defaults.set(true, forKey: Self.awaitingKey)
            defaults.removeObject(forKey: Self.answeredKey)
        }
        savePending()
        saveMirrored()
        defaults.set(true, forKey: Self.startedKey)
    }

    /// Something changed in `UserDefaults`: sends whichever synced keys now hold something new.
    func localChanged() {
        lock.lock(); defer { lock.unlock() }
        guard !applying else { return }
        let awaiting = defaults.bool(forKey: Self.awaitingKey)
        var owned = false
        for key in keys {
            let value = defaults.object(forKey: key)
            guard !Self.same(value, known[key]) else { continue }
            known[key] = value
            upload(value, forKey: key)
            if awaiting {
                // Until iCloud's first download finishes, a choice made here is this phone's own and
                // goes up again; the write may be dropped, so it hasn't gone through yet.
                if ownBeforeSync.insert(key).inserted { owned = true }
            } else if value != nil, mirrored.insert(key).inserted {
                owned = true
            }
        }
        if owned {
            applying = true; defer { applying = false }
            savePending()
            saveMirrored()
        }
    }

    /// iCloud brought changes from another phone, or word that its first download on this one is
    /// still going (`InitialSyncChange`, which also means writes made meanwhile were dropped).
    func cloudChanged(keys changed: [String]?, reason: Int?) {
        lock.lock(); defer { lock.unlock() }
        applying = true; defer { applying = false }
        let initial = reason == NSUbiquitousKeyValueStoreInitialSyncChange
        for key in changed ?? keys where keys.contains(key) {
            // The first download is still going and dropped this phone's own choices: they go up again.
            if initial, ownBeforeSync.contains(key) { continue }
            let remote = cloud.object(forKey: key)
            write(remote, forKey: key)
            if remote != nil { mirrored.insert(key) }
            ownBeforeSync.remove(key)
            known[key] = defaults.object(forKey: key)
        }
        saveMirrored()
        guard initial || reason == NSUbiquitousKeyValueStoreServerChange,
              defaults.bool(forKey: Self.awaitingKey) || !ownBeforeSync.isEmpty else { return }
        // This phone's own choices go up again: after an initial-sync notice because that write may
        // be dropped too (so they stay pending), after a server change because writes now stick.
        for key in ownBeforeSync where keys.contains(key) {
            let local = defaults.object(forKey: key)
            // Still downloading, a choice has gone through only if iCloud kept it; after a server
            // change the write sticks.
            if local != nil, !initial || Self.same(cloud.object(forKey: key), local) { mirrored.insert(key) }
            upload(local, forKey: key)
            known[key] = local
        }
        saveMirrored()
        if initial {
            // Still downloading: nothing is settled yet, but iCloud has answered.
            defaults.set(true, forKey: Self.answeredKey)
            return
        }
        // A server change means the first download is over: from now on a change from iCloud wins.
        ownBeforeSync = []
        savePending()
        defaults.removeObject(forKey: Self.awaitingKey)
        defaults.removeObject(forKey: Self.answeredKey)
    }

    /// Sends a value up, or removes it from iCloud when this phone has none.
    private func upload(_ value: Any?, forKey key: String) {
        if let value { cloud.set(value, forKey: key) } else { cloud.removeObject(forKey: key) }
    }

    /// Mirrors `ownBeforeSync` into `UserDefaults`, so it outlasts a relaunch.
    private func savePending() {
        if ownBeforeSync.isEmpty {
            defaults.removeObject(forKey: Self.pendingKey)
        } else {
            defaults.set(ownBeforeSync.sorted(), forKey: Self.pendingKey)
        }
    }

    /// Mirrors `mirrored` into `UserDefaults` when it changed, so it outlasts a relaunch.
    private func saveMirrored() {
        let saved = defaults.stringArray(forKey: Self.mirroredKey) ?? []
        guard Set(saved) != mirrored else { return }
        defaults.set(mirrored.sorted(), forKey: Self.mirroredKey)
    }

    /// Writes into `UserDefaults` only what differs, so an unchanged value never wakes the views.
    private func write(_ value: Any?, forKey key: String) {
        let current = defaults.object(forKey: key)
        guard !Self.same(value, current) else { return }
        if let value { defaults.set(value, forKey: key) } else { defaults.removeObject(forKey: key) }
    }

    private static func same(_ a: Any?, _ b: Any?) -> Bool {
        switch (a, b) {
        case (nil, nil): true
        case let (a as NSObject, b as NSObject): a.isEqual(b)
        default: false
        }
    }
}
