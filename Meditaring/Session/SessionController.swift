import SwiftData
import SwiftUI

@MainActor
@Observable
final class SessionController {
    enum Stage: Equatable {
        /// Asking how the meditator feels before the sit begins.
        case checkingIn
        case idle, running, paused(PauseCause)
        /// The bell has rung and the sit is kept, but the screen stays dark: the meditator may still
        /// have their eyes closed. It waits for the phone to be picked up, or a tap, before the summary.
        case resting(SitSummary)
        case finished(SitSummary)
    }

    /// `@AppStorage` key for replacing every sound with haptics.
    static let hapticsOnlyKey = SitCues.hapticsOnlyKey
    /// `@AppStorage` key for carrying on past the bell until the meditator ends the sit.
    nonisolated static let keepSittingKey = "keepSittingAfterBell"
    /// `@AppStorage` key for letting a sit fall silent while the phone lies face down. On unless turned off.
    static let faceDownSilencesKey = "faceDownSilences"
    /// `@AppStorage` key for a practice's bell each minute, kept per practice.
    nonisolated static func minuteBellKey(_ mode: SessionMode) -> String { "minuteBell.\(mode.rawValue)" }
    /// `@AppStorage` key for speaking each focus as it begins, kept per practice. On unless turned off.
    nonisolated static func speaksFocusesKey(_ mode: SessionMode) -> String { "speaksFocuses.\(mode.rawValue)" }

    /// Whether a practice names its focuses aloud: on until the meditator turns it off. Only Open
    /// awareness reads this; the practices with steps choose between bells and the voice (`FocusCue`).
    nonisolated static func speaksFocuses(_ mode: SessionMode, defaults: UserDefaults = .standard) -> Bool {
        defaults.object(forKey: speaksFocusesKey(mode)) as? Bool ?? true
    }
    /// `@AppStorage` key for saying the practice's allowing reminder halfway through, kept per practice.
    nonisolated static func remindsToAllowKey(_ mode: SessionMode) -> String { "remindsToAllow.\(mode.rawValue)" }

    /// Whether a practice says its allowing reminder: on until the meditator turns it off, since
    /// allowing is as much the practice as noticing. Never for a practice without one.
    nonisolated static func remindsToAllow(_ mode: SessionMode, defaults: UserDefaults = .standard) -> Bool {
        mode.allowingReminder != nil && (defaults.object(forKey: remindsToAllowKey(mode)) as? Bool ?? true)
    }
    /// `@AppStorage` key for how loud a practice's voice is, 0...1, kept per practice.
    nonisolated static func voiceVolumeKey(_ mode: SessionMode) -> String { "voiceVolume.\(mode.rawValue)" }

    nonisolated static func voiceVolume(_ mode: SessionMode, defaults: UserDefaults = .standard) -> Double {
        defaults.object(forKey: voiceVolumeKey(mode)) as? Double ?? CueVoice.defaultVoiceVolume
    }

    var stage: Stage = .idle
    var plan = SessionPlan(minutes: 5, pattern: nil)
    var mode = SessionMode.default
    var moment = BreathMoment(phase: .settling, cycleIndex: 0, progress: 0)
    var catches = CatchLog()
    var elapsed: Double = 0
    var pauses = PauseLog()
    /// How long the open pause has lasted, by the wall clock.
    var pauseElapsed: Double = 0
    /// Whether the phone lies face down, so the sit carries on in silence and taps on the glass don't count.
    var isFaceDown = false
    /// The meditator's own reason to sit, when this sit offers it back as it settles in.
    var why: String?
    /// The meditator's own words for the sit screen, in place of the practice's, if they wrote any.
    var ownWords: String?
    /// Whether the paused screen is asking to discard the sit, after its Discard sit button,
    /// Command-Delete or VoiceOver's Discard sit.
    var asksToDiscard = false
    /// Whether that ask paused the sit itself, so declining it carries on sitting rather than
    /// going back to the paused screen.
    var discardPausedSit = false
    var errorMessage: String?

    var catchCount: Int { catches.offsets.count }
    /// Seconds sat so far after the bell; 0 until it rings, and for sits that end at it.
    var extraSeconds: Double { plan.extraSeconds(sitSeconds: plan.sitSeconds(elapsed: elapsed)) }
    var isPresented: Bool { stage != .idle }

    /// Whether the summary is up, the sit over.
    var isFinished: Bool {
        if case .finished = stage { true } else { false }
    }

    /// Whether a sit is under way, running or paused.
    var isSitting: Bool {
        switch stage {
        case .running, .paused: true
        case .idle, .checkingIn, .resting, .finished: false
        }
    }

    /// Whether the sit is over and the screen is waiting, dark, for the eyes to open.
    var isResting: Bool {
        if case .resting = stage { true } else { false }
    }

    @ObservationIgnored var audio: SessionAudio?
    @ObservationIgnored let remote = RemoteCatchInput()
    @ObservationIgnored var ticker: Task<Void, Never>?
    @ObservationIgnored var sit: Sit?
    /// The sit that last finished and was kept, until the next one begins. Shaking undoes it.
    @ObservationIgnored var finishedSit: Sit?
    /// The sit last undone, until the next one begins. Shaking redoes it.
    @ObservationIgnored var undoneSit: SitSnapshot?
    @ObservationIgnored var context: ModelContext?
    @ObservationIgnored var lastSaved = ContinuousClock.now
    /// When the sit began, for timing pauses: the audio clock stands still during them.
    @ObservationIgnored var wallStart = ContinuousClock.now
    /// Whether the running sit is silent, so a return is felt as a tap instead of heard as a chime.
    @ObservationIgnored var hapticsOnly = false
    /// Whether the running sit plays sound with no haptics under it.
    @ObservationIgnored var soundOnly = false
    /// Whether the running sit's breath is felt only: no tone or recording, a tap at each step,
    /// even when the sit otherwise plays sound only.
    @ObservationIgnored var feelsBreath = false
    /// Whether the running sit rings a bell at each counted breath, if it counts them.
    @ObservationIgnored var countBells = true
    /// Whether the running sit taps its counts even while their bells are heard.
    @ObservationIgnored var countTaps = true
    /// What a return sounds like in the running sit; a vibration is felt even when the sit isn't silent.
    @ObservationIgnored var returnSound = ReturnSound.standard
    /// Whether the latest return rang its sound, so taking it back stops that ring and no older one.
    @ObservationIgnored var lastReturnChimed = false
    @ObservationIgnored let haptics = SessionHaptics()
    @ObservationIgnored let faceDown = FaceDownWatcher()
    @ObservationIgnored let pickUp = PickUpWatcher()
    /// Whether nothing is heard right now: a silent sit, or a phone lying face down.
    var silenced: Bool { hapticsOnly || isFaceDown }
    /// Whether the breath and pause taps are felt: always, unless the sit is sound only and the
    /// sound can be heard. Face down, the haptics take over even then, since nothing else is left.
    var feelsCues: Bool { !soundOnly || silenced }
    /// Says what has no recording aloud, a focus's name or the allowing reminder; nil when nothing needs it.
    @ObservationIgnored var speech: FocusSpeech?
    /// Whether this sit names its focuses, apart from `speech`, which may be there for the reminder alone.
    @ObservationIgnored var namesFocuses = false
    /// What the voice says for each focus, in the order this sit takes them: a scan from the head
    /// says the parts from the head down.
    @ObservationIgnored var focusWords: [String] = []
    /// Whether this sit's voice says the closing wish as its close begins.
    @ObservationIgnored var saysWish = false
    /// Starts the sit once the meditator has said how they feel, or skipped it.
    @ObservationIgnored var pendingBegin: ((Mood?) -> Void)?
    /// Whether this sit asks how the meditator feels, before and after.
    @ObservationIgnored var ratesMood = false
    #if DEBUG
    @ObservationIgnored var debugReturns: Task<Void, Never>?
    #endif
    @ObservationIgnored let health = HealthSync.shared
    @ObservationIgnored let live = SitLiveActivity()
}
