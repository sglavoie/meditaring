import AVFoundation
import Testing
@testable import Meditaring

struct FocusClipsTests {
    /// Writes a second of stereo tone at 44.1 kHz, unlike the engine's rate and channels.
    private func toneFile() throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).caf")
        let format = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 2)!
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: 44_100)!
        buffer.frameLength = 44_100
        for channel in 0..<2 {
            for i in 0..<44_100 { buffer.floatChannelData![channel][i] = 0.5 * sin(Float(i) * 0.05) }
        }
        let file = try AVAudioFile(forWriting: url, settings: format.settings)
        try file.write(from: buffer)
        return url
    }

    @Test func decodesToMonoAtTheEngineRate() throws {
        let samples = try #require(FocusClips.decode(try toneFile(), sampleRate: 48_000))
        #expect(abs(samples.count - 48_000) < 1_200)
        #expect((samples.map(abs).max() ?? 0) > 0.3)
    }

    @Test func everyFocusHasAClipName() {
        #expect(SessionMode.bodyScan.focusClipNames.prefix(2) == ["feet", "lower-legs"])
        #expect(SessionMode.lovingKindness.focusClipNames[2] == "someone-you-barely-know")
        #expect(SessionMode.natural.focusClipNames.isEmpty)
        #expect(!FocusClips(clips: [[0], nil]).isComplete)
        #expect(FocusClips(clips: [[0], [0]]).isComplete)
    }

    @Test func playsTheClipJustAfterTheFocusBegins() {
        let rate = 48_000.0
        let plan = SessionPlan(minutes: 1, pattern: nil, focuses: 1, leadIn: 0)
        let clock = AudioClock(sampleRate: rate)
        let clip = [Float](repeating: 1, count: Int(rate)) // a loud second, unmistakable over the cue tone
        let voice = CueVoice(plan: plan, clock: clock, clips: FocusClips(clips: [clip]), voiceLevel: 0.5)
        let frames = Int(rate * 2)
        let format = AVAudioFormat(standardFormatWithSampleRate: rate, channels: 1)!
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: AVAudioFrameCount(frames))!
        buffer.frameLength = AVAudioFrameCount(frames)
        voice.render(frameCount: frames, into: UnsafeMutableAudioBufferListPointer(buffer.mutableAudioBufferList))
        let samples = UnsafeBufferPointer(start: buffer.floatChannelData![0], count: frames)
        let delay = Int(FocusSpeech.delayAfterCue * rate)
        #expect(samples[delay - 2_000] < 0.3)
        #expect(samples[delay + 24_000] > 0.5 - 0.15)
    }

    @Test func voiceVolumeScalesTheLevel() {
        #expect(CueVoice.voiceLevel(volume: 0) == 0)
        #expect(CueVoice.voiceLevel(volume: 2) == CueVoice.voiceLevel(volume: 1))
        #expect(CueVoice.voiceLevel(volume: 0.5) < CueVoice.voiceLevel(volume: 1))
    }
}

struct VoiceSetsTests {
    let sets = VoiceSets(lines: ["1": ["feet", "lower-legs"], "2": ["feet", "lower-legs"], "3": ["feet"]])

    @Test func readsLanguageSetAndLineFromTheFileName() {
        #expect(VoiceSets.parse("fr--calm--lower-legs")! == ("fr", "calm", "lower-legs"))
        #expect(VoiceSets.parse("calm--lower-legs") == nil)
        #expect(VoiceSets.parse("lower-legs") == nil)
        #expect(VoiceSets.parse("en----feet") == nil)
        #expect(VoiceSets.parse("--1--feet") == nil)
        #expect(VoiceSets.resourceName(language: "es", set: "2", line: "feet") == "es--2--feet")
    }

    /// A folder of empty clips standing in for the app's bundle.
    private func bundle(with names: [String]) throws -> Bundle {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for name in names {
            try Data().write(to: folder.appendingPathComponent(name + "." + FocusClips.fileExtension))
        }
        return try #require(Bundle(url: folder))
    }

    @Test func readsOnlyTheAppLanguagesClips() throws {
        let bundle = try bundle(with: ["en--1--feet", "en--2--feet", "fr--a--feet", "fr--a--lower-legs",
                                       "breath-1--inhale-3"])
        #expect(VoiceSets(bundle: bundle, language: "fr").lines == ["a": ["feet", "lower-legs"]])
        #expect(VoiceSets(bundle: bundle, language: "en").lines == ["1": ["feet"], "2": ["feet"]])
        #expect(VoiceSets(bundle: bundle, language: "es").lines.isEmpty)
        #expect(VoiceSets.url(set: "a", line: "feet", language: "fr", bundle: bundle) != nil)
        #expect(VoiceSets.url(set: "a", line: "feet", language: "es", bundle: bundle) == nil)
    }

    @Test func aLanguageWithoutRecordingsLeavesEveryLineToTheSynthesizedVoice() throws {
        var random = SystemRandomNumberGenerator()
        let bundle = try bundle(with: ["en--1--feet"])
        let choice = VoiceSets(bundle: bundle, language: "fr").choose(for: ["feet"], avoiding: nil, using: &random)
        #expect(choice == VoiceSets.Choice(set: nil, sources: [nil]))
    }

    @Test func theTestsRunInEnglish() {
        #expect(VoiceSets.appLanguage == "en")
    }

    @Test func picksASetCoveringTheMostLinesAndNotTheLastOne() {
        var random = SystemRandomNumberGenerator()
        for _ in 0..<50 {
            let choice = sets.choose(for: ["feet", "lower-legs"], avoiding: "1", using: &random)
            #expect(choice.set == "2")
            #expect(choice.sources == ["2", "2"])
        }
    }

    @Test func repeatsTheLastSetWhenItIsTheOnlyCompleteOne() {
        var random = SystemRandomNumberGenerator()
        let one = VoiceSets(lines: ["1": ["feet", "lower-legs"], "3": ["feet"]])
        #expect(one.choose(for: ["feet", "lower-legs"], avoiding: "1", using: &random).set == "1")
    }

    @Test func borrowsAMissingLineFromAnotherSet() {
        var random = SystemRandomNumberGenerator()
        let patchy = VoiceSets(lines: ["a": ["feet", "lower-legs"], "b": ["feet", "whole-body"]])
        let choice = patchy.choose(for: ["feet", "lower-legs", "whole-body", "yourself"], avoiding: nil, using: &random)
        #expect(choice.set == "a" || choice.set == "b")
        #expect(choice.sources[2] == "b")
        #expect(choice.sources[1] == "a")
        #expect(choice.sources[3] == nil)
    }

    @Test func noRecordingsLeavesEveryLineToTheSynthesizedVoice() {
        var random = SystemRandomNumberGenerator()
        let choice = VoiceSets(lines: [:]).choose(for: ["feet"], avoiding: nil, using: &random)
        #expect(choice == VoiceSets.Choice(set: nil, sources: [nil]))
    }

    @Test func theAppBundlesAtLeastOneCompleteEnglishSet() {
        let bundled = VoiceSets(bundle: .main, language: "en")
        let needed = Set(SessionMode.allCases.flatMap(\.focusClipNames))
        #expect(bundled.lines.values.contains { needed.isSubset(of: $0) })
    }
}

struct FocusSpeechVoiceTests {
    @Test func speaksTheAppsLanguage() {
        let voices = AVSpeechSynthesisVoice.speechVoices()
        for language in ["en", "fr", "es"] where voices.contains(where: { $0.language.hasPrefix(language) }) {
            let voice = FocusSpeech.voice(for: language, preferredLanguages: ["en-US"], among: voices)
            #expect(voice?.language.hasPrefix(language) == true)
        }
    }

    @Test func prefersTheMeditatorsOwnVarietyOfTheLanguage() {
        let voices = AVSpeechSynthesisVoice.speechVoices()
        guard let canadian = voices.first(where: { $0.language == "fr-CA" }) else { return }
        let voice = FocusSpeech.voice(for: "fr", preferredLanguages: ["en-US", "fr-CA"], among: voices)
        #expect(voice?.language == canadian.language)
    }

    @Test func fallsBackToTheLanguagesUsualVariety() {
        #expect(FocusSpeech.standardVariety(of: "fr") == "fr-FR")
        #expect(FocusSpeech.standardVariety(of: "es") == "es-ES")
        #expect(FocusSpeech.standardVariety(of: "en") == "en-US")
        let voice = FocusSpeech.voice(for: "es", preferredLanguages: ["en-US"], among: [])
        #expect(voice == nil || voice?.language.hasPrefix("es") == true)
    }
}
