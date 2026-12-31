import Foundation

/// Which settings differ from the app's own, for the mark beside a changed row and beside each row
/// that opens a page holding one, and what **Reset this practice** puts back.
///
/// A setting that shows only under another counts only while it shows: the dimmed level under
/// dimming, Keep sounds still under Place sounds around you, Ratings as State of Mind under Rate
/// how you feel, a background sound's volume once a sound is chosen, the minute bell's sound once
/// the bell is on. Hidden, it changes nothing a sit does, so a mark would point at nothing to see.
@MainActor
struct SettingChanges {
    var defaults: UserDefaults = .standard

    // MARK: Settings

    /// Why you sit's one setting: showing the line before a sit.
    var why: Bool { !bool(Why.showsKey, true) }

    var practices: Bool { value(PracticeSet.storageKey, PracticeSet()) != PracticeSet() }

    var sitLengths: Bool { value(SitLengths.storageKey, SitLengths()) != SitLengths() }

    var sitsPlay: Bool { bool(SitCues.hapticsOnlyKey, false) || bool(SitCues.soundOnlyKey, false) }

    var returnSound: Bool { value(ReturnSound.storageKey, ReturnSound.standard) != ReturnSound.standard }

    var soundHaptics: Bool { sitsPlay || returnSound }

    /// The reminder's other rows show only once it's on, so on is the change.
    var reminder: Bool { bool(DailyReminder.enabledKey, false) }

    var faceDown: Bool { !bool(SessionController.faceDownSilencesKey, true) }

    var placesSounds: Bool { bool(SpatialSound.key, SpatialSound.defaultOn) != SpatialSound.defaultOn }

    var keepsSoundsStill: Bool { bool(SpatialSound.key, SpatialSound.defaultOn) && bool(SpatialSound.followsHeadKey, false) }

    var breathTones: Bool { value(BreathTones.storageKey, BreathTones()) != BreathTones() }

    var keepSitting: Bool { bool(SessionController.keepSittingKey, false) }

    var showsTapHint: Bool { !bool(SitTextBrightness.showHintKey, true) }

    var breathLight: Bool { bool(BreathLight.key, BreathLight.defaultOn) != BreathLight.defaultOn }

    var dims: Bool { !bool(SitTextBrightness.dimKey, true) }

    var dimLevel: Bool {
        bool(SitTextBrightness.dimKey, true) && double(SitTextBrightness.levelKey, SitTextBrightness.defaultLevel) != SitTextBrightness.defaultLevel
    }

    var followsSeasons: Bool { bool(SeasonalIcon.key, false) }

    var ratesMood: Bool { bool(Mood.ratingsKey, Mood.ratingsDefault) != Mood.ratingsDefault }

    var launchSound: Bool { bool(LaunchSound.key, LaunchSound.defaultOn) != LaunchSound.defaultOn }

    var fineTuning: Bool {
        faceDown || placesSounds || keepsSoundsStill || breathTones || keepSitting || showsTapHint
            || breathLight || dims || dimLevel || followsSeasons || ratesMood || launchSound
    }

    var mindfulMinutes: Bool { bool(HealthSync.mindfulKey, false) }

    var stateOfMind: Bool { bool(Mood.ratingsKey, Mood.ratingsDefault) && bool(HealthSync.stateOfMindKey, false) }

    var yourSits: Bool { mindfulMinutes || stateOfMind }

    // MARK: A practice

    /// Whether any of the practice's own settings differ, as **Reset this practice** would put back.
    func practice(_ mode: SessionMode) -> Bool {
        timing(mode) || counting(mode) || sitWords(mode) || scanPattern(mode) || cues(mode) || voice(mode) || mettaClose(mode)
            || breathCue(mode) || guidedStart(mode) || background(mode) || music(mode) || minuteBell(mode)
    }

    /// Body scan's pattern. The sweep's pace shows only once it sweeps, which is already a change.
    func scanPattern(_ mode: SessionMode) -> Bool {
        mode.choosesParts && ScanPattern.saved(defaults: defaults) != .default
    }

    /// The closing wishes, on being the change: their length and voice show only then.
    func mettaClose(_ mode: SessionMode) -> Bool {
        MettaClose.saved(mode, defaults: defaults).isOn
    }

    /// The cyclic sigh's two counts, or box breathing's four.
    func timing(_ mode: SessionMode) -> Bool {
        switch mode {
        case .cyclicSigh: value(SighTiming.storageKey, SighTiming()) != SighTiming()
        case .box: value(BoxTiming.storageKey, BoxTiming()) != BoxTiming()
        case .natural, .bodyScan, .lovingKindness, .openAwareness: false
        }
    }

    /// Natural breath's counting: its pace and marks show only once it's on.
    func counting(_ mode: SessionMode) -> Bool {
        mode.countsBreaths && BreathCounting.saved(defaults: defaults).isOn
    }

    /// The meditator's own words for the sit screen, for Natural breath and Open awareness.
    func sitWords(_ mode: SessionMode) -> Bool { SitWords.saved(mode, defaults: defaults) != nil }

    /// Body scan's and Loving-kindness's cues, with the parts while bells mark them and the voice's
    /// volume while it speaks. A body scan that sweeps has bells at its turns instead, and no cues to choose.
    func cues(_ mode: SessionMode) -> Bool {
        guard mode.hasSteps, !(mode.choosesParts && ScanPattern.saved(defaults: defaults) == .sweeps) else { return false }
        switch FocusCue.saved(mode, defaults: defaults) {
        case .voice: return true
        case .bells:
            return mode.choosesParts && FocusParts.saved(defaults: defaults) != FocusParts.standard
        }
    }

    /// Natural breath's and Open awareness's voice: its switches, and its volume while it speaks.
    func voice(_ mode: SessionMode) -> Bool {
        guard !mode.hasSteps else { return false }
        let speaks = !mode.focuses.isEmpty && SessionController.speaksFocuses(mode, defaults: defaults)
        let reminds = SessionController.remindsToAllow(mode, defaults: defaults)
        let speaksChanged = !mode.focuses.isEmpty && !speaks
        let remindsChanged = mode.allowingReminder != nil && !reminds
        let volumeChanged = (speaks || reminds) && SessionController.voiceVolume(mode, defaults: defaults) != CueVoice.defaultVoiceVolume
        return speaksChanged || remindsChanged || volumeChanged
    }

    /// The paced pair's breath cue, with the breathing's volume while a human breath plays.
    func breathCue(_ mode: SessionMode) -> Bool {
        mode.pattern() != nil && BreathSound.saved(mode, defaults: defaults) != .tones
    }

    /// A guided start rather than the whole sit, for the paced pair.
    func guidedStart(_ mode: SessionMode) -> Bool {
        GuidedStart.saved(mode, defaults: defaults).choice != .wholeSit
    }

    /// A sound chosen is the change: its volume and how long it plays show only then.
    func background(_ mode: SessionMode) -> Bool {
        value(BackgroundSound.storageKey(mode), BackgroundSound()).kind != .off
    }

    /// Music chosen is the change, as with a background sound.
    func music(_ mode: SessionMode) -> Bool { SitMusic.saved(mode, defaults: defaults).file != nil }

    /// The bell on is the change: which bell rings shows only then.
    func minuteBell(_ mode: SessionMode) -> Bool {
        defaults.bool(forKey: SessionController.minuteBellKey(mode))
    }

    /// The keys **Reset this practice** removes: the practice's own timing, counting, words, cues, voice,
    /// breath cue and its guided start, background sound, music and minute bell. Box and sigh timing, counting and body scan's
    /// parts are each read by one practice only, so they go with it. The breath tones stay: the
    /// cyclic sigh and box breathing share them. So do the sit lengths, which belong to the tree.
    static func practiceKeys(_ mode: SessionMode) -> [String] {
        var keys = [
            FocusCue.storageKey(mode),
            SessionController.speaksFocusesKey(mode),
            SessionController.remindsToAllowKey(mode),
            SessionController.voiceVolumeKey(mode),
            BreathSound.storageKey(mode),
            BreathSound.volumeKey(mode),
            BackgroundSound.storageKey(mode),
            SitMusic.storageKey(mode),
            SessionController.minuteBellKey(mode),
            MinuteBell.storageKey(mode),
        ]
        if SitWords.standard(mode) != nil { keys.append(SitWords.storageKey(mode)) }
        if mode.offersMettaClose { keys.append(MettaClose.storageKey(mode)) }
        if mode.pattern() != nil { keys.append(GuidedStart.storageKey(mode)) }
        switch mode {
        case .cyclicSigh: keys.append(SighTiming.storageKey)
        case .box: keys.append(BoxTiming.storageKey)
        case .natural: keys.append(BreathCounting.storageKey)
        case .bodyScan: keys += [FocusParts.storageKey, ScanPattern.storageKey, SweepMinutes.storageKey]
        case .lovingKindness, .openAwareness: break
        }
        return keys
    }

    /// Puts the practice's own settings back as the app has them. Removed rather than written, so
    /// each reads its default as on a new install; settings sync mirrors a removal to iCloud.
    func resetPractice(_ mode: SessionMode) {
        for key in Self.practiceKeys(mode) { defaults.removeObject(forKey: key) }
    }

    // MARK: Reading

    private func bool(_ key: String, _ standard: Bool) -> Bool {
        defaults.object(forKey: key) as? Bool ?? standard
    }

    private func double(_ key: String, _ standard: Double) -> Double {
        defaults.object(forKey: key) as? Double ?? standard
    }

    private func value<T: RawRepresentable>(_ key: String, _ standard: T) -> T where T.RawValue == String {
        defaults.string(forKey: key).flatMap { T(rawValue: $0) } ?? standard
    }
}
