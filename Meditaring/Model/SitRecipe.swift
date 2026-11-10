import Foundation

/// What a practice's sit will be, said in one line above its lengths: the breath's counts, how the
/// breath is carried, what the voice says, the sound beneath and the minute bells. In an eyes-free
/// practice this is what you'll hear once your eyes are closed, so it's said before you begin.
/// Only what a sit does is named; what it doesn't do is left out, rather than listed as "off".
struct SitRecipe: Equatable {
    var mode: SessionMode
    var box = BoxTiming()
    var sigh = SighTiming()
    var breathSound = BreathSound.tones
    var speaksFocuses = true
    var remindsToAllow = true
    var background = BackgroundSound()
    var minuteBells = false
    var minuteBell = MinuteBell.standard
    /// Haptics only in Settings: the sit is silent, so only the counts and the taps are named.
    var hapticsOnly = false

    /// The practice's settings as they're saved.
    static func saved(_ mode: SessionMode, defaults: UserDefaults = .standard) -> SitRecipe {
        SitRecipe(
            mode: mode,
            box: defaults.string(forKey: BoxTiming.storageKey).flatMap(BoxTiming.init(rawValue:)) ?? BoxTiming(),
            sigh: defaults.string(forKey: SighTiming.storageKey).flatMap(SighTiming.init(rawValue:)) ?? SighTiming(),
            breathSound: BreathSound.saved(mode, defaults: defaults),
            speaksFocuses: SessionController.speaksFocuses(mode, defaults: defaults),
            remindsToAllow: SessionController.remindsToAllow(mode, defaults: defaults),
            background: defaults.string(forKey: BackgroundSound.storageKey(mode)).flatMap(BackgroundSound.init(rawValue:))
                ?? BackgroundSound(),
            minuteBells: defaults.bool(forKey: SessionController.minuteBellKey(mode)),
            minuteBell: MinuteBell.saved(mode, defaults: defaults),
            hapticsOnly: defaults.bool(forKey: SitCues.hapticsOnlyKey))
    }

    /// The parts of the line, in the order a sit meets them.
    var parts: [String] {
        var parts: [String] = []
        if let timing { parts.append(timing) }
        if hapticsOnly {
            parts.append("silent, felt as taps")
            return parts
        }
        if mode.pattern() != nil {
            switch breathSound {
            case .tones: break
            case .human: parts.append("a human breath")
            case .haptics: parts.append("breath felt as taps")
            }
        }
        if !mode.focuses.isEmpty {
            switch mode {
            case .bodyScan: parts.append(speaksFocuses ? "each part named" : "tones, no voice")
            case .lovingKindness: parts.append(speaksFocuses ? "each person named" : "tones, no voice")
            default: if speaksFocuses { parts.append("voice at the start") }
            }
        }
        if remindsToAllow, let words = mode.allowingReminder {
            parts.append("\u{201C}\(words)\u{201D} midway")
        }
        if background.isOn {
            let name = background.kind.title.lowercasedFirst
            parts.append(background.fadeAfter.map { "\(name) for \($0) min" } ?? name)
        }
        if minuteBells {
            parts.append("\(minuteBell.title.lowercasedFirst) each minute")
        }
        return parts
    }

    /// The whole line, like "In 4 + 1, out 8 · brown noise · soft bell each minute". A sit with
    /// nothing set beyond its own cues says it plainly: quiet, then the bell.
    var line: String {
        let parts = parts
        guard !parts.isEmpty else { return "Quiet until the bell" }
        return parts.joined(separator: " · ").capitalizedFirst
    }

    /// The paced breath's counts in seconds; a box hold set to 0 is skipped, as the sit skips it.
    private var timing: String? {
        switch mode {
        case .cyclicSigh:
            return "in \(sigh.inhale) + \(SighTiming.topUp), out \(sigh.exhale)"
        case .box:
            var steps = ["in \(box.inhale)"]
            if box.holdIn > 0 { steps.append("hold \(box.holdIn)") }
            steps.append("out \(box.exhale)")
            if box.holdOut > 0 { steps.append("hold \(box.holdOut)") }
            return steps.joined(separator: ", ")
        case .natural, .bodyScan, .lovingKindness, .openAwareness:
            return nil
        }
    }
}

extension String {
    /// "the feet" → "The feet", for a list or the start of a line. An opening quote is looked past,
    /// so a line that starts with a quoted reminder still starts with a capital: "“Let it be” midway".
    var capitalizedFirst: String {
        guard let first = firstIndex(where: \.isLetter) else { return self }
        guard self[..<first].allSatisfy({ "\u{201C}\u{2018}\"'(".contains($0) }) else { return self }
        return self[..<first] + self[first...].prefix(1).uppercased() + self[index(after: first)...]
    }

    /// "Brown noise" as it reads mid-sentence: "brown noise". Leaves an acronym alone.
    var lowercasedFirst: String {
        guard let first, !(dropFirst().first?.isUppercase ?? false) else { return self }
        return first.lowercased() + dropFirst()
    }
}
