import Foundation

/// The meditator's own music under a sit, chosen per practice: one of the files in `MusicLibrary`,
/// how loud, and whether it repeats. Persisted as "loop@0.50@Rain.mp3".
struct SitMusic: Sendable, Equatable, RawRepresentable {
    static let defaultVolume = 0.5

    /// The file's name in `MusicLibrary`; nil for no music.
    var file: String?
    /// 0...1, as set on the slider.
    var volume = defaultVolume
    /// Starts over until the sit ends, rather than playing once and leaving quiet.
    var loops = true

    static func storageKey(_ mode: SessionMode) -> String { "music.\(mode.rawValue)" }

    static func saved(_ mode: SessionMode, defaults: UserDefaults = .standard) -> SitMusic {
        defaults.string(forKey: storageKey(mode)).flatMap(SitMusic.init(rawValue:)) ?? SitMusic()
    }

    init(file: String? = nil, volume: Double = defaultVolume, loops: Bool = true) {
        self.file = file
        self.volume = min(1, max(0, volume))
        self.loops = loops
    }

    init?(rawValue: String) {
        // The file's name comes last, since it may hold an @ of its own.
        let parts = rawValue.split(separator: "@", maxSplits: 2, omittingEmptySubsequences: false)
        guard parts.count == 3, let volume = Double(parts[1]) else { return nil }
        self.init(file: parts[2].isEmpty ? nil : String(parts[2]), volume: volume, loops: parts[0] == "loop")
    }

    var rawValue: String { "\(loops ? "loop" : "once")@\(String(format: "%.2f", volume))@\(file ?? "")" }

    /// How loud the player plays the file. Squared, so the slider feels even to the ear, and kept
    /// under full scale, so a loud recording leaves room for the bells over it.
    var level: Float { Float(0.7 * volume * volume) }

    /// A file's name as it's shown, without its extension.
    static func title(_ file: String) -> String { (file as NSString).deletingPathExtension }
}
