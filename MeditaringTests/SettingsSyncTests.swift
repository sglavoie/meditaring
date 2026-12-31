import Foundation
import Testing
@testable import Meditaring

/// iCloud's key-value store, kept in memory, counting what's written to it.
final class MemoryCloud: SettingsCloud {
    var values: [String: Any] = [:]
    private(set) var writes: [String] = []
    /// Drops every write, as iCloud does while its first download is still going.
    var dropsWrites = false

    func object(forKey key: String) -> Any? { values[key] }
    func set(_ value: Any?, forKey key: String) {
        writes.append(key)
        if !dropsWrites { values[key] = value }
    }
    func removeObject(forKey key: String) {
        writes.append(key)
        if !dropsWrites { values[key] = nil }
    }
    func synchronize() -> Bool { true }
}

@MainActor
struct SettingsSyncTests {
    let defaults = UserDefaults(suiteName: "SettingsSyncTests.\(UUID().uuidString)")!
    let cloud = MemoryCloud()

    /// The keys that stay on each phone: the reminder, Apple Health, what depends on this phone's
    /// headphones or permissions, and the screens' own state.
    static let staysKeys = [
        DailyReminder.enabledKey, DailyReminder.minutesKey, DailyReminder.anchorKey,
        DailyReminder.customRoutineKey, ReminderWeek.storageKey,
        HealthSync.mindfulKey, HealthSync.stateOfMindKey,
        SessionController.faceDownSilencesKey, SpatialSound.key, SpatialSound.followsHeadKey,
        SeasonalIcon.key, SitMusic.storageKey(.natural),
        "homePage", "statsPeriod", "treeSeenAt", TreeHint.seenKey, TreeHint.shownAtKey,
        SitTextBrightness.hintRetiredKey, StartingPlan.introSeenKey, StartingPlan.startedKey,
        Why.lastShownKey, YearOfRings.celebratedKey,
        VoiceSets.lastSetKey(.bodyScan), BreathSets.lastSetKey(.cyclicSigh), "sessionMinutes.natural",
        TreeSummary.key, PendingSit.key, SettingsSync.startedKey, SettingsSync.pendingKey,
        SettingsSync.awaitingKey, SettingsSync.answeredKey, SettingsSync.mirroredKey,
    ]

    private func sync() -> SettingsSync { SettingsSync(defaults: defaults, cloud: cloud) }

    @Test func aLocalChangeGoesOut() {
        let sync = sync()
        sync.start()
        defer { sync.stop() }
        defaults.set(ReturnSound.bowl.rawValue, forKey: ReturnSound.storageKey)
        defaults.set(0.3, forKey: SessionController.voiceVolumeKey(.bodyScan))
        #expect(cloud.values[ReturnSound.storageKey] as? String == ReturnSound.bowl.rawValue)
        #expect(cloud.values[SessionController.voiceVolumeKey(.bodyScan)] as? Double == 0.3)

        defaults.removeObject(forKey: ReturnSound.storageKey)
        #expect(cloud.values[ReturnSound.storageKey] == nil)
    }

    @Test func aRemoteChangeComesInWithoutBeingSentBack() {
        let sync = sync()
        sync.start()
        defer { sync.stop() }
        let before = cloud.writes.count
        cloud.values[SitCues.hapticsOnlyKey] = true
        cloud.values[LengthChoice.customKey("box")] = 25
        sync.cloudChanged(keys: [SitCues.hapticsOnlyKey, LengthChoice.customKey("box")],
                          reason: NSUbiquitousKeyValueStoreServerChange)
        #expect(defaults.bool(forKey: SitCues.hapticsOnlyKey))
        #expect(defaults.integer(forKey: LengthChoice.customKey("box")) == 25)
        #expect(cloud.writes.count == before)

        cloud.values[SitCues.hapticsOnlyKey] = nil
        sync.cloudChanged(keys: [SitCues.hapticsOnlyKey], reason: NSUbiquitousKeyValueStoreServerChange)
        #expect(defaults.object(forKey: SitCues.hapticsOnlyKey) == nil)
    }

    @Test func onFirstLaunchValuesInICloudWinOverDefaults() {
        cloud.values[BoxTiming.storageKey] = "5-5-5-5"
        cloud.values[PracticeSet.storageKey] = "box"
        let sync = sync()
        sync.start()
        defer { sync.stop() }
        #expect(defaults.string(forKey: BoxTiming.storageKey) == "5-5-5-5")
        #expect(defaults.string(forKey: PracticeSet.storageKey) == "box")
        #expect(defaults.object(forKey: SighTiming.storageKey) == nil)
        #expect(cloud.writes.isEmpty)
    }

    @Test func onFirstLaunchThisPhonesOwnChoicesGoUp() {
        defaults.set(ReturnSound.bowl.rawValue, forKey: ReturnSound.storageKey)
        cloud.values[ReturnSound.storageKey] = ReturnSound.tingsha.rawValue
        cloud.values[Mood.ratingsKey] = true
        let sync = sync()
        sync.start()
        defer { sync.stop() }
        #expect(cloud.values[ReturnSound.storageKey] as? String == ReturnSound.bowl.rawValue)
        #expect(defaults.string(forKey: ReturnSound.storageKey) == ReturnSound.bowl.rawValue)
        #expect(defaults.bool(forKey: Mood.ratingsKey))

        // iCloud's first answer drops what was written before it; this phone's choice goes up again.
        cloud.values[ReturnSound.storageKey] = ReturnSound.tingsha.rawValue
        sync.cloudChanged(keys: [ReturnSound.storageKey], reason: NSUbiquitousKeyValueStoreInitialSyncChange)
        #expect(cloud.values[ReturnSound.storageKey] as? String == ReturnSound.bowl.rawValue)
        #expect(defaults.string(forKey: ReturnSound.storageKey) == ReturnSound.bowl.rawValue)

        // From then on another phone's change is taken.
        cloud.values[ReturnSound.storageKey] = ReturnSound.chime.rawValue
        sync.cloudChanged(keys: [ReturnSound.storageKey], reason: NSUbiquitousKeyValueStoreServerChange)
        #expect(defaults.string(forKey: ReturnSound.storageKey) == ReturnSound.chime.rawValue)
    }

    @Test func iCloudsFirstAnswerOnALaterLaunchKeepsThisPhonesChoice() {
        defaults.set(ReturnSound.bowl.rawValue, forKey: ReturnSound.storageKey)
        var first: SettingsSync? = sync()
        first?.start()
        first?.stop()
        first = nil

        // iCloud first answers only on the next launch, having dropped what was sent before it.
        cloud.values[ReturnSound.storageKey] = ReturnSound.tingsha.rawValue
        let next = sync()
        next.start()
        defer { next.stop() }
        #expect(defaults.string(forKey: ReturnSound.storageKey) == ReturnSound.bowl.rawValue)
        cloud.values[ReturnSound.storageKey] = ReturnSound.tingsha.rawValue
        next.cloudChanged(keys: [ReturnSound.storageKey], reason: NSUbiquitousKeyValueStoreInitialSyncChange)
        #expect(defaults.string(forKey: ReturnSound.storageKey) == ReturnSound.bowl.rawValue)
        #expect(cloud.values[ReturnSound.storageKey] as? String == ReturnSound.bowl.rawValue)
        // An initial-sync notice means the download is still going, so the choice stays pending.
        #expect(defaults.stringArray(forKey: SettingsSync.pendingKey) == [ReturnSound.storageKey])
        #expect(defaults.bool(forKey: SettingsSync.awaitingKey))

        // A server change ends it: another phone's change is taken from now on, on this launch
        // and the next.
        cloud.values[ReturnSound.storageKey] = ReturnSound.chime.rawValue
        next.cloudChanged(keys: [ReturnSound.storageKey], reason: NSUbiquitousKeyValueStoreServerChange)
        #expect(defaults.string(forKey: ReturnSound.storageKey) == ReturnSound.chime.rawValue)
        #expect(defaults.object(forKey: SettingsSync.pendingKey) == nil)
        #expect(defaults.object(forKey: SettingsSync.awaitingKey) == nil)
        #expect(defaults.object(forKey: SettingsSync.answeredKey) == nil)
        next.stop()
        cloud.values[ReturnSound.storageKey] = ReturnSound.tingsha.rawValue
        let third = sync()
        third.start()
        defer { third.stop() }
        #expect(defaults.string(forKey: ReturnSound.storageKey) == ReturnSound.tingsha.rawValue)
    }

    @Test func aChoiceMadeBeforeICloudFirstAnswersIsKept() {
        let sync = sync()
        sync.start()
        defer { sync.stop() }
        defaults.set(ReturnSound.bowl.rawValue, forKey: ReturnSound.storageKey)
        #expect(defaults.stringArray(forKey: SettingsSync.pendingKey) == [ReturnSound.storageKey])

        cloud.values[ReturnSound.storageKey] = ReturnSound.tingsha.rawValue
        sync.cloudChanged(keys: [ReturnSound.storageKey], reason: NSUbiquitousKeyValueStoreInitialSyncChange)
        #expect(defaults.string(forKey: ReturnSound.storageKey) == ReturnSound.bowl.rawValue)
        #expect(cloud.values[ReturnSound.storageKey] as? String == ReturnSound.bowl.rawValue)

        cloud.values[ReturnSound.storageKey] = ReturnSound.chime.rawValue
        sync.cloudChanged(keys: [ReturnSound.storageKey], reason: NSUbiquitousKeyValueStoreServerChange)
        #expect(defaults.string(forKey: ReturnSound.storageKey) == ReturnSound.chime.rawValue)
    }

    @Test func aChoiceOutlastsRepeatedInitialSyncNotices() {
        defaults.set(ReturnSound.bowl.rawValue, forKey: ReturnSound.storageKey)
        let sync = sync()
        sync.start()
        defer { sync.stop() }
        // Each notice says the first download is still going and the retry was dropped again.
        for _ in 0..<3 {
            cloud.values[ReturnSound.storageKey] = ReturnSound.tingsha.rawValue
            sync.cloudChanged(keys: [ReturnSound.storageKey], reason: NSUbiquitousKeyValueStoreInitialSyncChange)
            #expect(defaults.string(forKey: ReturnSound.storageKey) == ReturnSound.bowl.rawValue)
            #expect(cloud.values[ReturnSound.storageKey] as? String == ReturnSound.bowl.rawValue)
        }

        // A server change for another key ends the download: the choice goes up for good.
        cloud.values[ReturnSound.storageKey] = ReturnSound.tingsha.rawValue
        cloud.values[Mood.ratingsKey] = true
        sync.cloudChanged(keys: [Mood.ratingsKey], reason: NSUbiquitousKeyValueStoreServerChange)
        #expect(cloud.values[ReturnSound.storageKey] as? String == ReturnSound.bowl.rawValue)
        #expect(defaults.object(forKey: SettingsSync.pendingKey) == nil)

        cloud.values[ReturnSound.storageKey] = ReturnSound.chime.rawValue
        sync.cloudChanged(keys: [ReturnSound.storageKey], reason: NSUbiquitousKeyValueStoreServerChange)
        #expect(defaults.string(forKey: ReturnSound.storageKey) == ReturnSound.chime.rawValue)
    }

    @Test func aChoiceOutlastsARelaunchBetweenInitialSyncNotices() {
        defaults.set(ReturnSound.bowl.rawValue, forKey: ReturnSound.storageKey)
        var first: SettingsSync? = sync()
        first?.start()
        cloud.values[ReturnSound.storageKey] = ReturnSound.tingsha.rawValue
        first?.cloudChanged(keys: [ReturnSound.storageKey], reason: NSUbiquitousKeyValueStoreInitialSyncChange)
        first?.stop()
        first = nil

        // The retry was dropped too: iCloud still holds its own value at the next launch.
        cloud.values[ReturnSound.storageKey] = ReturnSound.tingsha.rawValue
        let next = sync()
        next.start()
        defer { next.stop() }
        #expect(defaults.string(forKey: ReturnSound.storageKey) == ReturnSound.bowl.rawValue)
        #expect(cloud.values[ReturnSound.storageKey] as? String == ReturnSound.bowl.rawValue)

        cloud.values[ReturnSound.storageKey] = ReturnSound.tingsha.rawValue
        next.cloudChanged(keys: [ReturnSound.storageKey], reason: NSUbiquitousKeyValueStoreInitialSyncChange)
        #expect(defaults.string(forKey: ReturnSound.storageKey) == ReturnSound.bowl.rawValue)
        #expect(cloud.values[ReturnSound.storageKey] as? String == ReturnSound.bowl.rawValue)

        cloud.values[ReturnSound.storageKey] = ReturnSound.chime.rawValue
        next.cloudChanged(keys: [ReturnSound.storageKey], reason: NSUbiquitousKeyValueStoreServerChange)
        #expect(defaults.string(forKey: ReturnSound.storageKey) == ReturnSound.chime.rawValue)
    }

    @Test(arguments: [false, true])
    func aDroppedChoiceOutlastsARelaunchWhenICloudHasNoValue(madeWhileWaiting: Bool) {
        // iCloud holds nothing for this key and drops every write until its first download ends.
        cloud.dropsWrites = true
        if !madeWhileWaiting { defaults.set(ReturnSound.bowl.rawValue, forKey: ReturnSound.storageKey) }
        var first: SettingsSync? = sync()
        first?.start()
        if madeWhileWaiting { defaults.set(ReturnSound.bowl.rawValue, forKey: ReturnSound.storageKey) }
        for _ in 0..<3 {
            first?.cloudChanged(keys: [Mood.ratingsKey], reason: NSUbiquitousKeyValueStoreInitialSyncChange)
        }
        #expect(cloud.values[ReturnSound.storageKey] == nil)
        first?.stop()
        first = nil

        // Relaunched: the choice never reached iCloud, so it isn't read as removed by another phone.
        let next = sync()
        next.start()
        defer { next.stop() }
        #expect(defaults.string(forKey: ReturnSound.storageKey) == ReturnSound.bowl.rawValue)
        #expect(defaults.stringArray(forKey: SettingsSync.pendingKey) == [ReturnSound.storageKey])
        next.cloudChanged(keys: [Mood.ratingsKey], reason: NSUbiquitousKeyValueStoreInitialSyncChange)
        #expect(defaults.string(forKey: ReturnSound.storageKey) == ReturnSound.bowl.rawValue)
        #expect(defaults.stringArray(forKey: SettingsSync.pendingKey) == [ReturnSound.storageKey])

        // The download ends and writes stick: the choice goes up at last.
        cloud.dropsWrites = false
        cloud.values[Mood.ratingsKey] = true
        next.cloudChanged(keys: [Mood.ratingsKey], reason: NSUbiquitousKeyValueStoreServerChange)
        #expect(cloud.values[ReturnSound.storageKey] as? String == ReturnSound.bowl.rawValue)
        #expect(defaults.object(forKey: SettingsSync.pendingKey) == nil)

        // From then on another phone's change and removal are taken.
        cloud.values[ReturnSound.storageKey] = ReturnSound.chime.rawValue
        next.cloudChanged(keys: [ReturnSound.storageKey], reason: NSUbiquitousKeyValueStoreServerChange)
        #expect(defaults.string(forKey: ReturnSound.storageKey) == ReturnSound.chime.rawValue)
        cloud.values[ReturnSound.storageKey] = nil
        next.cloudChanged(keys: [ReturnSound.storageKey], reason: NSUbiquitousKeyValueStoreServerChange)
        #expect(defaults.object(forKey: ReturnSound.storageKey) == nil)
    }

    @Test func onLaterLaunchesICloudWins() {
        defaults.set(true, forKey: SettingsSync.startedKey)
        defaults.set(ReturnSound.bowl.rawValue, forKey: ReturnSound.storageKey)
        defaults.set(true, forKey: BreathLight.key)
        cloud.values[ReturnSound.storageKey] = ReturnSound.tingsha.rawValue
        let sync = sync()
        sync.start()
        defer { sync.stop() }
        #expect(defaults.string(forKey: ReturnSound.storageKey) == ReturnSound.tingsha.rawValue)
        // A value only this phone has goes up.
        #expect(cloud.values[BreathLight.key] as? Bool == true)
    }

    @Test func aRemovalFromAnotherPhoneWhileThisOneWasClosedIsKept() {
        defaults.set(ReturnSound.bowl.rawValue, forKey: ReturnSound.storageKey)
        var first: SettingsSync? = sync()
        first?.start()
        first?.cloudChanged(keys: [ReturnSound.storageKey], reason: NSUbiquitousKeyValueStoreInitialSyncChange)
        #expect(cloud.values[ReturnSound.storageKey] as? String == ReturnSound.bowl.rawValue)
        first?.stop()
        first = nil

        // Another phone resets the practice while this one is closed.
        cloud.values[ReturnSound.storageKey] = nil
        let writes = cloud.writes.count
        let next = sync()
        next.start()
        defer { next.stop() }
        #expect(defaults.object(forKey: ReturnSound.storageKey) == nil)
        #expect(cloud.values[ReturnSound.storageKey] == nil)
        #expect(cloud.writes.count == writes)

        // A choice made here afterwards still goes up.
        defaults.set(ReturnSound.chime.rawValue, forKey: ReturnSound.storageKey)
        #expect(cloud.values[ReturnSound.storageKey] as? String == ReturnSound.chime.rawValue)
    }

    @Test func aValueThatNeverWentThroughICloudStillGoesUpOnALaterLaunch() {
        // Synced on an earlier launch, but this key never reached iCloud (an install from before
        // keys were tracked, or a key newly synced).
        defaults.set(true, forKey: SettingsSync.startedKey)
        defaults.set([PracticeSet.storageKey], forKey: SettingsSync.mirroredKey)
        defaults.set(ReturnSound.bowl.rawValue, forKey: ReturnSound.storageKey)
        let sync = sync()
        sync.start()
        defer { sync.stop() }
        #expect(cloud.values[ReturnSound.storageKey] as? String == ReturnSound.bowl.rawValue)
        #expect(defaults.string(forKey: ReturnSound.storageKey) == ReturnSound.bowl.rawValue)
    }

    @Test func staysKeysAreNeverSent() {
        for key in Self.staysKeys {
            #expect(!SettingsSync.syncedKeys.contains(key), "\(key) should stay on this phone")
            defaults.set("set before sync", forKey: key)
        }
        let sync = sync()
        sync.start()
        defer { sync.stop() }
        for key in Self.staysKeys { defaults.set("changed", forKey: key) }
        cloud.values[HealthSync.mindfulKey] = true
        sync.cloudChanged(keys: [HealthSync.mindfulKey], reason: NSUbiquitousKeyValueStoreServerChange)
        #expect(cloud.writes.isEmpty)
        #expect(defaults.string(forKey: HealthSync.mindfulKey) == "changed")
    }

    @Test func everyPracticeChoiceSyncs() {
        let keys = Set(SettingsSync.syncedKeys)
        #expect(keys.count == SettingsSync.syncedKeys.count)
        for mode in SessionMode.allCases {
            #expect(keys.contains(BackgroundSound.storageKey(mode)))
            #expect(keys.contains(MinuteBell.storageKey(mode)))
            #expect(keys.contains(SessionController.minuteBellKey(mode)))
            #expect(keys.contains(FocusCue.storageKey(mode)))
            #expect(keys.contains(BreathSound.volumeKey(mode)))
            #expect(keys.contains(LengthChoice.storageKey(mode.rawValue)))
        }
        #expect(keys.contains(LengthChoice.storageKey("all")))
        for key in [SitLengths.storageKey, BreathCounting.storageKey, FocusParts.storageKey,
                    SitCues.soundOnlyKey, BreathTones.storageKey, SessionController.keepSittingKey,
                    LaunchSound.key, SitTextBrightness.showHintKey, Why.showsKey] {
            #expect(keys.contains(key))
        }
    }
}
