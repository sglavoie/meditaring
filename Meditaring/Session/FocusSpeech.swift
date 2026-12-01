import AVFoundation

/// Speaks a focus's name with the system's synthesized voice, for a focus with no recording
/// (`FocusClips`), and plays samples in settings. It speaks through the app's own audio session,
/// so it mixes with the cues and keeps working with the phone locked.
@MainActor
final class FocusSpeech {
    private let synthesizer = AVSpeechSynthesizer()
    private var player: AVAudioPlayer?
    /// The practice's voice volume, 0...1.
    var volume: Double
    /// The set the last sample came from, so tapping again plays another voice.
    private var lastSampleSet: String?

    init(volume: Double = CueVoice.defaultVoiceVolume) {
        self.volume = volume
    }

    /// Lets the focus tone swell in before the word, so the two don't step on each other.
    nonisolated static let delayAfterCue = 0.7

    /// Focus `focus`'s name (the first by default), as a sit would say it: a recording, from a
    /// different set each time there's more than one, or the synthesized voice.
    func sample(_ mode: SessionMode, focus: Int = 0, bundle: Bundle = .main) {
        let names = mode.focusClipNames, words = mode.spokenFocuses
        guard names.indices.contains(focus), words.indices.contains(focus) else { return }
        sample(line: names[focus], words: words[focus], bundle: bundle)
    }

    /// The practice's allowing reminder, as a sit would say it.
    func sampleReminder(_ mode: SessionMode, bundle: Bundle = .main) {
        guard let name = mode.allowingReminderClipName, let words = mode.allowingReminder else { return }
        sample(line: name, words: words, bundle: bundle)
    }

    /// The closing wish, as a sit would say it.
    func sampleWish(bundle: Bundle = .main) {
        sample(line: MettaClose.clipName, words: MettaClose.wish, bundle: bundle)
    }

    private func sample(line name: String, words: String, bundle: Bundle) {
        stop()
        var random = SystemRandomNumberGenerator()
        let choice = VoiceSets(bundle: bundle).choose(for: [name], avoiding: lastSampleSet, using: &random)
        if let set = choice.set, let url = VoiceSets.url(set: set, line: name, bundle: bundle),
           let player = try? AVAudioPlayer(contentsOf: url) {
            lastSampleSet = set
            activatePlayback()
            let level = Float(CueVoice.voiceLevel(volume: volume))
            player.volume = DebugAudio.level(level)
            player.play()
            DebugSoundtrack.played(player, volume: level)
            self.player = player
        } else {
            speak(words, delay: 0)
        }
    }

    func speak(_ text: String, delay: Double = FocusSpeech.delayAfterCue) {
        synthesizer.stopSpeaking(at: .immediate)
        activatePlayback()
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = Self.voice
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate * 0.82
        utterance.pitchMultiplier = 0.95
        utterance.volume = DebugAudio.level(Float(min(1, 0.4 + volume * 0.6)))
        utterance.preUtteranceDelay = delay
        synthesizer.speak(utterance)
    }

    /// Holds a word mid-sentence for a pause, to finish it on resuming.
    func setPaused(_ paused: Bool) {
        if paused {
            synthesizer.pauseSpeaking(at: .word)
        } else {
            synthesizer.continueSpeaking()
        }
    }

    func stop() {
        synthesizer.stopSpeaking(at: .word)
        player?.stop()
        player = nil
    }

    /// A sample heard from settings, outside a sit, still plays with the ring switch on silent.
    private func activatePlayback() {
        let session = AVAudioSession.sharedInstance()
        if session.category != .playback {
            try? session.setCategory(.playback, mode: .default)
        }
        try? session.setActive(true)
    }

    /// The clearest voice installed in the app's language: the meditator's own variety of it
    /// (en-GB, fr-CA, es-MX…) when a voice speaks it, then the best quality (premium, enhanced,
    /// default), then the language's usual one. Worked out once: iOS relaunches the app when its
    /// language changes.
    static let voice: AVSpeechSynthesisVoice? = voice(for: VoiceSets.appLanguage,
                                                      preferredLanguages: Locale.preferredLanguages,
                                                      among: AVSpeechSynthesisVoice.speechVoices())

    /// The usual variety of each language the app speaks, when the meditator's own has no voice.
    nonisolated static func standardVariety(of language: String) -> String {
        switch language {
        case "fr": "fr-FR"
        case "es": "es-ES"
        default: "en-US"
        }
    }

    nonisolated static func voice(for language: String, preferredLanguages: [String],
                                  among voices: [AVSpeechSynthesisVoice]) -> AVSpeechSynthesisVoice? {
        let standard = standardVariety(of: language)
        let preferred = preferredLanguages.first { $0.hasPrefix(language) }
            .map { String($0.prefix(while: { $0 != "@" })) } ?? standard
        let speaking = voices.filter { $0.language.hasPrefix(language) }
        func rank(_ voice: AVSpeechSynthesisVoice) -> (Int, Int, Int) {
            let quality = switch voice.quality {
            case .premium: 2
            case .enhanced: 1
            default: 0
            }
            return (voice.language == preferred ? 1 : 0, quality, voice.language == standard ? 1 : 0)
        }
        return speaking.max { rank($0) < rank($1) } ?? AVSpeechSynthesisVoice(language: preferred)
    }
}
