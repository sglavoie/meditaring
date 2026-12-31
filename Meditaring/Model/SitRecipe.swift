import Foundation

/// What a practice's sit will be, said in one line above its lengths: the breath's counts, how the
/// breath is carried, what the voice says, the sound beneath and the minute bells. In an eyes-free
/// practice this is what you'll hear once your eyes are closed, so it's said before you begin.
/// Only what a sit does is named; what it doesn't do is left out, rather than listed as "off".
struct SitRecipe: Equatable {
    var mode: SessionMode
    var box = BoxTiming()
    var sigh = SighTiming()
    var counting = BreathCounting()
    var breathSound = BreathSound.tones
    /// How long the paced breath is guided before it's handed back.
    var guidedStart = GuidedStart()
    /// Whether Open awareness's voice names the practice as it begins.
    var speaksFocuses = true
    /// What marks each move in a practice with steps: rising bells or the voice.
    var focusCue = FocusCue.default
    /// How many parts Body scan's bells move through.
    var focusParts = FocusParts.standard
    /// How Body scan moves through the body, and how long each of its sweeps takes.
    var scanPattern = ScanPattern.default
    var sweepMinutes = SweepMinutes.standard
    /// The closing wishes, for the practices that offer them.
    var mettaClose = MettaClose()
    var remindsToAllow = true
    var background = BackgroundSound()
    var music = SitMusic()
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
            counting: BreathCounting.saved(defaults: defaults),
            breathSound: BreathSound.saved(mode, defaults: defaults),
            guidedStart: GuidedStart.saved(mode, defaults: defaults),
            speaksFocuses: SessionController.speaksFocuses(mode, defaults: defaults),
            focusCue: FocusCue.saved(mode, defaults: defaults),
            focusParts: FocusParts.saved(defaults: defaults),
            scanPattern: ScanPattern.saved(defaults: defaults),
            sweepMinutes: SweepMinutes.saved(defaults: defaults),
            mettaClose: MettaClose.saved(mode, defaults: defaults),
            remindsToAllow: SessionController.remindsToAllow(mode, defaults: defaults),
            background: defaults.string(forKey: BackgroundSound.storageKey(mode)).flatMap(BackgroundSound.init(rawValue:))
                ?? BackgroundSound(),
            music: SitMusic.saved(mode, defaults: defaults),
            minuteBells: defaults.bool(forKey: SessionController.minuteBellKey(mode)),
            minuteBell: MinuteBell.saved(mode, defaults: defaults),
            hapticsOnly: defaults.bool(forKey: SitCues.hapticsOnlyKey) && Hardware.hasHaptics)
    }

    /// One part of the line, said two ways: as it opens the line and as it reads after a " · ".
    /// Both are whole entries in the catalog, so no letter is ever changed to fit.
    struct Part: Equatable {
        var opening: String
        var inLine: String
    }

    /// The parts of the line as they read after the first, in the order a sit meets them.
    var parts: [String] { pieces.map(\.inLine) }

    /// The parts of the line, in the order a sit meets them.
    private var pieces: [Part] {
        var pieces: [Part] = []
        if let timing { pieces.append(timing) }
        if mode.pattern() != nil, let minutes = guidedStart.minutes {
            pieces.append(Part(
                opening: String(localized: "Guided for \(minutes) min", comment: "Recipe line above a paced practice's lengths, at its start: the breath is guided for its first minutes, then the sit carries on unpaced"),
                inLine: String(localized: "guided for \(minutes) min", comment: "Recipe line above a paced practice's lengths, after a ' · ': the breath is guided for its first minutes, then the sit carries on unpaced")))
        }
        if hapticsOnly {
            pieces.append(Part(
                opening: String(localized: "Silent, felt as taps", comment: "Recipe line above a practice's lengths, at its start: a sit with haptics only"),
                inLine: String(localized: "silent, felt as taps", comment: "Recipe line above a practice's lengths, after a ' · ': a sit with haptics only")))
            return pieces
        }
        if mode.pattern() != nil {
            switch breathSound {
            case .tones: break
            case .human: pieces.append(Part(
                opening: String(localized: "A human breath", comment: "Recipe line above a practice's lengths, at its start: the paced breath is a recorded human breath"),
                inLine: String(localized: "a human breath", comment: "Recipe line above a practice's lengths, after a ' · ': the paced breath is a recorded human breath")))
            case .haptics: pieces.append(Part(
                opening: String(localized: "Breath felt as taps", comment: "Recipe line above a practice's lengths, at its start: the paced breath is felt as haptic taps"),
                inLine: String(localized: "breath felt as taps", comment: "Recipe line above a practice's lengths, after a ' · ': the paced breath is felt as haptic taps")))
            }
        }
        if !mode.focuses.isEmpty {
            let parts = focusParts
            switch (mode, focusCue, mode.choosesParts ? scanPattern : .default) {
            case (.bodyScan, _, .sweeps):
                let minutes = sweepMinutes
                pieces.append(Part(
                    opening: String(localized: "Sweeps, \(minutes) min each way", comment: "Recipe line above the Body scan's lengths, at its start: attention sweeps head to feet and back, each sweep one way lasting so many minutes"),
                    inLine: String(localized: "sweeps, \(minutes) min each way", comment: "Recipe line above the Body scan's lengths, after a ' · ': attention sweeps head to feet and back, each sweep one way lasting so many minutes")))
            case (.bodyScan, .bells, .down): pieces.append(Part(
                opening: String(localized: "Falling bells, \(parts) parts from the head", comment: "Recipe line above the Body scan's lengths, at its start: a scan from the head down, a bell falling in pitch at each of the meditator's chosen number of parts"),
                inLine: String(localized: "falling bells, \(parts) parts from the head", comment: "Recipe line above the Body scan's lengths, after a ' · ': a scan from the head down, a bell falling in pitch at each of the meditator's chosen number of parts")))
            case (.bodyScan, .voice, .down): pieces.append(Part(
                opening: String(localized: "Each part named, from the head", comment: "Recipe line above the Body scan's lengths, at its start: a scan from the head down, the voice naming each body part"),
                inLine: String(localized: "each part named, from the head", comment: "Recipe line above the Body scan's lengths, after a ' · ': a scan from the head down, the voice naming each body part")))
            case (.bodyScan, .bells, _): pieces.append(Part(
                opening: String(localized: "Rising bells, \(parts) parts", comment: "Recipe line above the Body scan's lengths, at its start: a bell rising in pitch marks each of the meditator's chosen number of parts"),
                inLine: String(localized: "rising bells, \(parts) parts", comment: "Recipe line above the Body scan's lengths, after a ' · ': a bell rising in pitch marks each of the meditator's chosen number of parts")))
            case (.bodyScan, .voice, _): pieces.append(Part(
                opening: String(localized: "Each part named", comment: "Recipe line above the Body scan's lengths, at its start: the voice names each body part"),
                inLine: String(localized: "each part named", comment: "Recipe line above the Body scan's lengths, after a ' · ': the voice names each body part")))
            case (.lovingKindness, .bells, _): pieces.append(Part(
                opening: String(localized: "Rising bells", comment: "Recipe line above Loving-kindness's lengths, at its start: a bell rising in pitch marks each person in the circle"),
                inLine: String(localized: "rising bells", comment: "Recipe line above Loving-kindness's lengths, after a ' · ': a bell rising in pitch marks each person in the circle")))
            case (.lovingKindness, .voice, _): pieces.append(Part(
                opening: String(localized: "Each person named", comment: "Recipe line above Loving-kindness's lengths, at its start: the voice names each person"),
                inLine: String(localized: "each person named", comment: "Recipe line above Loving-kindness's lengths, after a ' · ': the voice names each person")))
            default: if speaksFocuses { pieces.append(Part(
                opening: String(localized: "Voice at the start", comment: "Recipe line above a practice's lengths, at its start: the voice speaks once as the sit begins"),
                inLine: String(localized: "voice at the start", comment: "Recipe line above a practice's lengths, after a ' · ': the voice speaks once as the sit begins"))) }
            }
        }
        // The words quoted are `SessionMode.allowingReminder`'s, the voice's line: keep them in step.
        if remindsToAllow, mode.allowingReminder != nil {
            pieces.append(Part(
                opening: String(localized: "\u{201C}Let it be\u{201D} midway", comment: "Recipe line above a practice's lengths, at its start: the voice says 'let it be' halfway through; quote the voice's own line"),
                inLine: String(localized: "\u{201C}let it be\u{201D} midway", comment: "Recipe line above a practice's lengths, after a ' · ': the voice says 'let it be' halfway through; quote the voice's own line")))
        }
        if mettaClose.isOn, mode.offersMettaClose {
            let minutes = mettaClose.minutes
            pieces.append(Part(
                opening: String(localized: "Mettā to close, \(minutes) min", comment: "Recipe line above a practice's lengths, at its start: the sit's last minutes are good wishes for all beings (mettā, loving-kindness in Pali)"),
                inLine: String(localized: "mettā to close, \(minutes) min", comment: "Recipe line above a practice's lengths, after a ' · ': the sit's last minutes are good wishes for all beings (mettā, loving-kindness in Pali)")))
        }
        if background.isOn {
            let kind = background.kind
            pieces.append(background.fadeAfter.map { minutes in
                Part(opening: String(localized: "\(kind.title) for \(minutes) min", comment: "Recipe line above a practice's lengths: a background sound that fades after some minutes; the sound's name comes capitalized at the line's start ('Brown noise') and as it reads mid-sentence after a ' · ' ('brown noise')"),
                     inLine: String(localized: "\(kind.titleInSentence) for \(minutes) min", comment: "Recipe line above a practice's lengths: a background sound that fades after some minutes; the sound's name comes capitalized at the line's start ('Brown noise') and as it reads mid-sentence after a ' · ' ('brown noise')"))
            } ?? Part(opening: kind.title, inLine: kind.titleInSentence))
        }
        if music.file != nil {
            pieces.append(Part(
                opening: String(localized: "Your music", comment: "The meditator's own audio file played under a sit: a row and its page in Practice settings, and the recipe line above a practice's lengths, at its start"),
                inLine: String(localized: "your music", comment: "Recipe line above a practice's lengths, after a ' · ': the meditator's own audio file plays under the sit")))
        }
        if minuteBells {
            pieces.append(Part(
                opening: String(localized: "\(minuteBell.title) each minute", comment: "Recipe line above a practice's lengths: the bell rung every minute; its name comes capitalized at the line's start ('Soft bell') and as it reads mid-sentence after a ' · ' ('soft bell')"),
                inLine: String(localized: "\(minuteBell.titleInSentence) each minute", comment: "Recipe line above a practice's lengths: the bell rung every minute; its name comes capitalized at the line's start ('Soft bell') and as it reads mid-sentence after a ' · ' ('soft bell')")))
        }
        return pieces
    }

    /// The whole line, like "In 4 + 1, out 8 · brown noise · soft bell each minute". A sit with
    /// nothing set beyond its own cues says it plainly: quiet, then the bell.
    var line: String {
        let pieces = pieces
        guard let first = pieces.first else {
            return String(localized: "Quiet until the bell", comment: "Recipe line above a practice's lengths, when a sit has nothing beyond its own cues")
        }
        return ([first.opening] + pieces.dropFirst().map(\.inLine)).joined(separator: " · ")
    }

    /// The paced breath's counts in seconds; a box hold set to 0 is skipped, as the sit skips it.
    /// For Natural breath, its count to ten, when it counts.
    /// Every arrangement is its own sentence, so a language orders and words them as it likes.
    private var timing: Part? {
        switch mode {
        case .cyclicSigh:
            let (inhale, topUp, exhale) = (sigh.inhale, SighTiming.topUp, sigh.exhale)
            return Part(
                opening: String(localized: "In \(inhale) + \(topUp), out \(exhale)", comment: "Recipe line above the Cyclic sigh's lengths, at its start: seconds in, the top-up sip, seconds out"),
                inLine: String(localized: "in \(inhale) + \(topUp), out \(exhale)", comment: "Recipe line above the Cyclic sigh's lengths, after a ' · ': seconds in, the top-up sip, seconds out"))
        case .box:
            let (inhale, holdIn, exhale, holdOut) = (box.inhale, box.holdIn, box.exhale, box.holdOut)
            return switch (holdIn > 0, holdOut > 0) {
            case (true, true): Part(
                opening: String(localized: "In \(inhale), hold \(holdIn), out \(exhale), hold \(holdOut)", comment: "Recipe line above Box breathing's lengths, at its start: seconds in, held, out, held"),
                inLine: String(localized: "in \(inhale), hold \(holdIn), out \(exhale), hold \(holdOut)", comment: "Recipe line above Box breathing's lengths, after a ' · ': seconds in, held, out, held"))
            case (true, false): Part(
                opening: String(localized: "In \(inhale), hold \(holdIn), out \(exhale)", comment: "Recipe line above Box breathing's lengths, at its start: seconds in, held, out (no hold after)"),
                inLine: String(localized: "in \(inhale), hold \(holdIn), out \(exhale)", comment: "Recipe line above Box breathing's lengths, after a ' · ': seconds in, held, out (no hold after)"))
            case (false, true): Part(
                opening: String(localized: "In \(inhale), out \(exhale), hold \(holdOut)", comment: "Recipe line above Box breathing's lengths, at its start: seconds in, out, held (no hold after the inhale)"),
                inLine: String(localized: "in \(inhale), out \(exhale), hold \(holdOut)", comment: "Recipe line above Box breathing's lengths, after a ' · ': seconds in, out, held (no hold after the inhale)"))
            case (false, false): Part(
                opening: String(localized: "In \(inhale), out \(exhale)", comment: "Recipe line above Box breathing's lengths, at its start: seconds in, out (no holds)"),
                inLine: String(localized: "in \(inhale), out \(exhale)", comment: "Recipe line above Box breathing's lengths, after a ' · ': seconds in, out (no holds)"))
            }
        case .natural:
            guard counting.isOn else { return nil }
            let seconds = counting.seconds
            return switch (counting.bells, counting.taps) {
            case (true, true): Part(
                opening: String(localized: "Count to 10 with bells and taps, \(seconds) s each", comment: "Recipe line above Natural breath's lengths, at its start: breaths counted one to ten, a bell and a tap at each, every so many seconds"),
                inLine: String(localized: "count to 10 with bells and taps, \(seconds) s each", comment: "Recipe line above Natural breath's lengths, after a ' · ': breaths counted one to ten, a bell and a tap at each, every so many seconds"))
            case (true, false): Part(
                opening: String(localized: "Count to 10 with bells, \(seconds) s each", comment: "Recipe line above Natural breath's lengths, at its start: breaths counted one to ten, a bell at each, every so many seconds"),
                inLine: String(localized: "count to 10 with bells, \(seconds) s each", comment: "Recipe line above Natural breath's lengths, after a ' · ': breaths counted one to ten, a bell at each, every so many seconds"))
            case (false, _): Part(
                opening: String(localized: "Count to 10 with taps, \(seconds) s each", comment: "Recipe line above Natural breath's lengths, at its start: breaths counted one to ten, felt as a tap at each, every so many seconds, with no bells"),
                inLine: String(localized: "count to 10 with taps, \(seconds) s each", comment: "Recipe line above Natural breath's lengths, after a ' · ': breaths counted one to ten, felt as a tap at each, every so many seconds, with no bells"))
            }
        case .bodyScan, .lovingKindness, .openAwareness:
            return nil
        }
    }
}

extension String {
    /// "after I walk the dog" → "After I walk the dog": the meditator's own words, to open a
    /// sentence. An opening quote is looked past: "“coffee” first" → "“Coffee” first". Never for
    /// translated text, which the catalog already gives in the case it's shown in.
    var capitalizedFirst: String {
        guard let first = firstIndex(where: \.isLetter) else { return self }
        guard self[..<first].allSatisfy({ "\u{201C}\u{2018}\"'(".contains($0) }) else { return self }
        return self[..<first] + self[first...].prefix(1).uppercased(with: .current) + self[index(after: first)...]
    }
}
