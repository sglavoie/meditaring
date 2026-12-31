import AVFoundation
import Testing
@testable import Meditaring

/// The meditator's own music: how the choice is kept, the files behind it, and what playing once means.
@MainActor
struct SitMusicTests {
    let defaults = UserDefaults(suiteName: "SitMusicTests.\(UUID().uuidString)")!
    let root = FileManager.default.temporaryDirectory.appending(path: "SitMusicTests-\(UUID().uuidString)")
    var library: URL { root.appending(path: "library") }

    /// A quarter second of silence, or of a steady level, to tell two files apart.
    private func wav(_ name: String, level: Int16 = 0) throws -> URL {
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        let url = root.appending(path: name)
        try ReturnChime.wav([Int16](repeating: level, count: 2_000), sampleRate: 8_000).write(to: url)
        return url
    }

    @Test func theChoiceReadsBackAsKept() {
        for music in [SitMusic(), SitMusic(file: "Rain.mp3", volume: 0.25, loops: false), SitMusic(file: "me@home @2.m4a")] {
            #expect(SitMusic(rawValue: music.rawValue) == music)
        }
        #expect(SitMusic(rawValue: "loop@loud@Rain.mp3") == nil)
        #expect(SitMusic(rawValue: "") == nil)
    }

    @Test func filesAreCopiedInOnceAndNeverReplaceEachOther() async throws {
        let original = try wav("Rain.wav")
        #expect(try await MusicLibrary.add(original, to: library) == "Rain.wav")
        #expect(try await MusicLibrary.add(original, to: library) == "Rain.wav")
        #expect(MusicLibrary.files(in: library) == ["Rain.wav"])
        let other = try wav("Rain.wav", level: 100)
        #expect(try await MusicLibrary.add(other, to: library) == "Rain 2.wav")
        #expect(MusicLibrary.files(in: library) == ["Rain 2.wav", "Rain.wav"])
        #expect(FileManager.default.fileExists(atPath: original.path))
    }

    @Test func aFileThatCannotPlayIsTurnedAway() async throws {
        let fake = try wav("Notes.mp3")
        try Data("not music".utf8).write(to: fake)
        await #expect(throws: MusicLibrary.Unplayable.self) { try await MusicLibrary.add(fake, to: library) }
        #expect(MusicLibrary.files(in: library).isEmpty)
    }

    @Test func deletingAFileLeavesItsPracticesWithoutMusic() async throws {
        let file = try await MusicLibrary.add(wav("Rain.wav"), to: library)
        defaults.set(SitMusic(file: file, volume: 0.3).rawValue, forKey: SitMusic.storageKey(.natural))
        defaults.set(SitMusic(file: "Sea.wav").rawValue, forKey: SitMusic.storageKey(.box))
        try MusicLibrary.remove(file, from: library, defaults: defaults)
        #expect(MusicLibrary.files(in: library).isEmpty)
        #expect(SitMusic.saved(.natural, defaults: defaults) == SitMusic(volume: 0.3))
        #expect(SitMusic.saved(.box, defaults: defaults).file == "Sea.wav")
    }

    @Test func onlyAChosenFileIsAChangeAndResetClearsIt() {
        let changes = SettingChanges(defaults: defaults)
        defaults.set(SitMusic(volume: 0.9, loops: false).rawValue, forKey: SitMusic.storageKey(.natural))
        #expect(!changes.practice(.natural))
        defaults.set(SitMusic(file: "Rain.wav").rawValue, forKey: SitMusic.storageKey(.natural))
        #expect(changes.practice(.natural) && !changes.practice(.box))
        changes.resetPractice(.natural)
        #expect(SitMusic.saved(.natural, defaults: defaults) == SitMusic())
    }

    @Test func aSitGoesOnWithoutAMissingFile() {
        #expect(MusicPlayer(SitMusic(), in: library) == nil)
        #expect(MusicPlayer(SitMusic(file: "Gone.wav"), in: library) == nil)
    }

    @Test func musicPlayedOnceStaysOverAfterAPause() async throws {
        let file = try await MusicLibrary.add(wav("Rain.wav"), to: library)
        let player = try #require(MusicPlayer(SitMusic(file: file, volume: 0, loops: false), in: library))
        await withCheckedContinuation { done in
            player.onEnd = { done.resume() }
            player.audioPlayerDidFinishPlaying(try! .init(contentsOf: library.appending(path: file)), successfully: true)
        }
        player.setPaused(true)
        player.setPaused(false)
        #expect(!player.isPlaying)
    }
}
