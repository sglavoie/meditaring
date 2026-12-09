import SwiftData
import SwiftUI

extension SessionController {
    /// The recordings this sit's voice reads from: one set for the whole sit, another than last time.
    /// `focuses` asks for the focus names, by their index among the practice's, in the order the sit
    /// says them; `reminder` for the allowing reminder, `wish` for the closing wish. Nil when none is wanted.
    func voiceClips(for mode: SessionMode, focuses: [Int], reminder: Bool, wish: Bool,
                            volume: Double) -> (focuses: [URL?], reminder: URL?, wish: URL?, level: Double)? {
        let clipNames = mode.focusClipNames
        let names = focuses.compactMap { clipNames.indices.contains($0) ? clipNames[$0] : nil }
        let reminderName = reminder ? mode.allowingReminderClipName : nil
        let wishName = wish ? MettaClose.clipName : nil
        let needed = names + [reminderName, wishName].compactMap { $0 }
        guard !needed.isEmpty else { return nil }
        let defaults = UserDefaults.standard
        var random = SystemRandomNumberGenerator()
        let choice = VoiceSets().choose(for: needed, avoiding: defaults.string(forKey: VoiceSets.lastSetKey(mode)),
                                        using: &random)
        if let set = choice.set { defaults.set(set, forKey: VoiceSets.lastSetKey(mode)) }
        let urls = zip(choice.sources, needed).map { set, line in set.flatMap { VoiceSets.url(set: $0, line: line) } }
        let reminderURL = reminderName == nil ? nil : urls[names.count]
        let wishURL = wishName == nil ? nil : urls[urls.count - 1]
        return (Array(urls.prefix(names.count)), reminderURL, wishURL, CueVoice.voiceLevel(volume: volume))
    }

    /// The set this sit breathes with: one for the whole sit, another than last time. Nil when the
    /// app has none, and the tones play as usual.
    func breathRecordings(for mode: SessionMode, plan: SessionPlan,
                                  volume: Double) -> (urls: [BreathSets.Kind: [URL]], level: Double)? {
        let defaults = UserDefaults.standard
        var random = SystemRandomNumberGenerator()
        let sets = BreathSets.bundled
        let needsTopUp = plan.pattern?.steps.contains { $0.phase == .topUp } ?? false
        guard let set = sets.choose(needsTopUp: needsTopUp, avoiding: defaults.string(forKey: BreathSets.lastSetKey(mode)),
                                    using: &random) else { return nil }
        defaults.set(set, forKey: BreathSets.lastSetKey(mode))
        return (sets.urls(set: set), BreathSound.level(volume: volume))
    }

    func speakFocus() {
        let words = focusWords
        guard namesFocuses, let speech, !isFaceDown, words.indices.contains(moment.focus), audio?.clips.clip(for: moment.focus) == nil
        else { return }
        speech.speak(words[moment.focus])
    }

    /// The closing wish in the synthesized voice, when it has no recording.
    func speakWish() {
        guard saysWish, let speech, !isFaceDown, audio?.hasWishClip == false else { return }
        speech.speak(MettaClose.wish, delay: MettaClose.wishDelay)
    }

    /// The allowing reminder in the synthesized voice, when it has no recording.
    func speakReminder() {
        guard let speech, !isFaceDown, audio?.hasReminderClip == false, let words = mode.allowingReminder else { return }
        speech.speak(words, delay: 0)
    }

    /// Also runs while paused, so a sit killed mid-pause keeps that pause, close to its length.
    func save() {
        guard let sit, let context else { return }
        pauses.update(now: wallNow)
        sit.sitSeconds = plan.sitSeconds(elapsed: elapsed)
        sit.extraSeconds = plan.extraSeconds(sitSeconds: sit.sitSeconds)
        // Once the bell has rung the sit was sat in full, so it stays complete if the app is killed.
        // An open-ended sit is complete as soon as it's long enough to keep: it has no bell to reach.
        if elapsed >= plan.totalDuration || (plan.isOpenEnded && sit.sitSeconds >= Sit.minimumSeconds) {
            sit.completed = true
        }
        sit.catchOffsets = catches.offsets
        sit.pauses = pauses.pauses
        try? context.save()
        lastSaved = .now
    }
}
