import AVFoundation

/// The audio files the meditator added to play under their sits, shared by every practice. The
/// folder is the list: each file is a copy kept under its own name, so it plays offline and after
/// the original is gone. The files stay on this device.
enum MusicLibrary {
    static let folder = URL.applicationSupportDirectory.appending(path: "Music", directoryHint: .isDirectory)

    /// A file the system can't decode, or that's copy-protected.
    struct Unplayable: LocalizedError {
        var errorDescription: String? {
            String(localized: "It may be copy-protected, or in a format this device can't play. MP3, M4A, Apple Lossless, WAV, AIFF, FLAC and CAF files work.", comment: "Practice settings, Your music: the alert's message when a chosen file can't be played")
        }
    }

    static func files(in folder: URL = folder) -> [String] {
        let urls = try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil, options: .skipsHiddenFiles)
        return (urls ?? []).map(\.lastPathComponent).sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    /// Copies `source` in and returns the name it's kept under. Off the main actor, since a file in
    /// iCloud Drive may have to download first.
    static func add(_ source: URL, to folder: URL = folder) async throws -> String {
        let files = FileManager.default
        let scoped = source.startAccessingSecurityScopedResource()
        defer { if scoped { source.stopAccessingSecurityScopedResource() } }
        // Checked before it joins the list, so a file that can't play never shows there.
        let copy = files.temporaryDirectory.appending(path: "\(UUID().uuidString).\(source.pathExtension)")
        defer { try? files.removeItem(at: copy) }
        var problem: NSError?
        var copied = Result<Void, any Error>.success(())
        NSFileCoordinator().coordinate(readingItemAt: source, error: &problem) { url in
            copied = Result { try files.copyItem(at: url, to: copy) }
        }
        if let problem { throw problem }
        try copied.get()
        guard let player = try? AVAudioPlayer(contentsOf: copy), player.duration > 0 else { throw Unplayable() }
        // A copy may keep its original's protection, and a sit plays on with the phone locked.
        try? files.setAttributes([.protectionKey: FileProtectionType.completeUntilFirstUserAuthentication], ofItemAtPath: copy.path)

        try files.createDirectory(at: folder, withIntermediateDirectories: true)
        let title = SitMusic.title(source.lastPathComponent)
        var name = source.lastPathComponent
        var number = 2
        while files.fileExists(atPath: folder.appending(path: name).path) {
            // The same file added again is the one already here.
            if files.contentsEqual(atPath: copy.path, andPath: folder.appending(path: name).path) { return name }
            name = "\(title) \(number).\(source.pathExtension)"
            number += 1
        }
        try files.moveItem(at: copy, to: folder.appending(path: name))
        return name
    }

    /// Deletes the app's copy, and leaves every practice that played it without music.
    static func remove(_ file: String, from folder: URL = folder, defaults: UserDefaults = .standard) throws {
        try FileManager.default.removeItem(at: folder.appending(path: file))
        for mode in SessionMode.allCases {
            var music = SitMusic.saved(mode, defaults: defaults)
            guard music.file == file else { continue }
            music.file = nil
            defaults.set(music.rawValue, forKey: SitMusic.storageKey(mode))
        }
    }
}
