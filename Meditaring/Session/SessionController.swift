import SwiftData
import SwiftUI

struct SitSummary: Equatable {
    var mode: SessionMode
    var minutes: Double
    /// Paced breaths taken; nil for an unpaced sit.
    var breaths: Int?
    var returns: Int
    var completed: Bool
    /// False when the sit was too short to keep, so it grew no ring.
    var saved = true

    /// A short sit that was kept can be undone, in case it began by mistake.
    var canUndo: Bool { saved && minutes * 60 < Sit.undoSeconds }
}

@MainActor
@Observable
final class SessionController {
    enum Stage: Equatable {
        case idle, running, finished(SitSummary)
    }

    /// `@AppStorage` key for replacing every sound with haptics.
    static let hapticsOnlyKey = "hapticsOnly"

    private(set) var stage: Stage = .idle
    private(set) var plan = SessionPlan(minutes: 5, pattern: nil)
    private(set) var mode = SessionMode.default
    private(set) var moment = BreathMoment(phase: .settling, cycleIndex: 0, progress: 0)
    private(set) var catches = CatchLog()
    private(set) var elapsed: Double = 0
    var errorMessage: String?

    var catchCount: Int { catches.offsets.count }
    var isPresented: Bool { stage != .idle }

    @ObservationIgnored private var audio: SessionAudio?
    @ObservationIgnored private let remote = RemoteCatchInput()
    @ObservationIgnored private var ticker: Task<Void, Never>?
    @ObservationIgnored private var sit: Sit?
    /// The sit that last finished and was kept, until the next one begins. Shaking undoes it.
    @ObservationIgnored private var finishedSit: Sit?
    /// The sit last undone, until the next one begins. Shaking redoes it.
    @ObservationIgnored private var undoneSit: SitSnapshot?
    @ObservationIgnored private var context: ModelContext?
    @ObservationIgnored private var lastSaved: Double = 0
    /// Whether the running sit is silent, so a return is felt as a tap instead of heard as a chime.
    @ObservationIgnored private var hapticsOnly = false
    @ObservationIgnored private let haptics = SessionHaptics()

    func begin(mode: SessionMode, box: BoxTiming, minutes: Int, hapticsOnly: Bool = false,
               context: ModelContext) {
        guard stage == .idle else { return }
        let plan = SessionPlan(minutes: minutes, pattern: mode.pattern(box: box))
        let audio = SessionAudio()
        do {
            try audio.start(plan: plan, audible: !hapticsOnly)
        } catch {
            errorMessage = "Couldn't start the session audio: \(error.localizedDescription)"
            return
        }

        let sit = Sit(startedAt: .now, plannedSeconds: plan.totalDuration, mode: mode,
                      timing: mode.timing(box: box))
        context.insert(sit)
        try? context.save()

        finishedSit = nil
        undoneSit = nil
        self.plan = plan
        self.mode = mode
        self.audio = audio
        self.sit = sit
        self.context = context
        self.hapticsOnly = hapticsOnly
        catches = CatchLog()
        elapsed = 0
        lastSaved = 0
        moment = plan.moment(at: 0)
        haptics.start()

        // Keep the screen from auto-locking so a tap anywhere always lands.
        UIApplication.shared.isIdleTimerDisabled = true
        remote.activate(duration: plan.totalDuration) { [weak self] in self?.markCatch() }
        stage = .running

        ticker = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(100))
                self?.tick()
            }
        }
    }

    func markCatch() {
        guard stage == .running, let clock = audio?.clock else { return }
        elapsed = clock.elapsed
        guard catches.record(at: elapsed) else { return }
        // A return is heard as a chime, or felt instead when the sit is silent.
        if hapticsOnly { haptics.returned() } else { audio?.chime() }
    }

    /// Ends the sit early. Whatever was sat still grows a ring.
    func end() {
        finish(completed: false)
    }

    func dismissSummary() {
        stage = .idle
    }

    /// Removes the sit the summary is showing, as if it never began.
    func undo() {
        guard case .finished(let summary) = stage, summary.canUndo else { return }
        undoLastSit()
    }

    /// The sit a shake would undo: the last one kept since the app opened, if it's still there.
    /// Nothing can be undone while a sit is running.
    var undoableSit: Sit? {
        guard stage != .running, let finishedSit, finishedSit.modelContext != nil,
              !finishedSit.isDeleted else { return nil }
        return finishedSit
    }

    /// What a shake would offer: undoing the last sit kept, or redoing the one just undone.
    var shakeAction: ShakeAction? {
        guard stage != .running else { return nil }
        if let sit = undoableSit { return .undo(sit.snapshot) }
        return undoneSit.map(ShakeAction.redo)
    }

    /// Removes the last sit kept, as if it never began, and leaves its summary if it's showing.
    func undoLastSit() {
        guard let sit = undoableSit, let context else { return }
        undoneSit = sit.snapshot
        context.delete(sit)
        try? context.save()
        finishedSit = nil
        stage = .idle
    }

    /// Puts back the sit just undone, ring and all.
    func redoLastSit() {
        guard stage != .running, let undoneSit, let context else { return }
        let sit = undoneSit.makeSit()
        context.insert(sit)
        try? context.save()
        finishedSit = sit
        self.undoneSit = nil
    }

    private func tick() {
        guard stage == .running, let clock = audio?.clock else { return }
        elapsed = clock.elapsed
        let previous = moment.phase
        moment = plan.moment(at: elapsed)
        if moment.phase != previous { haptics.cue(moment.phase) }
        if moment.phase == .finished {
            finish(completed: true)
        } else if elapsed - lastSaved >= 10 {
            save()
        }
    }

    private func finish(completed: Bool) {
        guard stage == .running else { return }
        ticker?.cancel()
        ticker = nil
        remote.deactivate()
        UIApplication.shared.isIdleTimerDisabled = false
        // Let the closing bell ring out; an early end, or a silent sit, stops at once.
        audio?.stop(after: completed && !hapticsOnly ? .seconds(6) : .zero)
        audio = nil
        if completed && hapticsOnly { haptics.closing() }
        haptics.stop()

        let sitSeconds = min(elapsed, plan.totalDuration)
        let saved = completed || sitSeconds >= Sit.minimumSeconds
        if let sit, let context {
            if !saved {
                context.delete(sit)
            } else {
                sit.sitSeconds = sitSeconds
                sit.catchOffsets = catches.offsets
                sit.completed = completed
            }
            try? context.save()
        }
        finishedSit = saved ? sit : nil
        sit = nil

        let breaths = plan.pattern == nil ? nil : (completed ? plan.cycles : moment.cycleIndex)
        stage = .finished(SitSummary(mode: mode,
                                     minutes: sitSeconds / 60,
                                     breaths: breaths,
                                     returns: catchCount,
                                     completed: completed,
                                     saved: saved))
    }

    private func save() {
        guard let sit, let context else { return }
        sit.sitSeconds = elapsed
        sit.catchOffsets = catches.offsets
        try? context.save()
        lastSaved = elapsed
    }
}
