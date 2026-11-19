import Foundation
import SwiftData

/// One meditation session. Saved when it starts and updated as it goes,
/// so a sit survives the app being killed partway through.
///
/// Every property has a default because CloudKit sync requires it.
@Model
final class Sit {
    var startedAt: Date = Date.distantPast
    var plannedSeconds: Double = 0
    /// The whole sit, including any time sat on after the bell.
    var sitSeconds: Double = 0
    /// The part of `sitSeconds` sat after the bell, by choice. 0 for every sit that ended at the
    /// bell or early, and for every sit saved before sitting on was possible.
    var extraSeconds: Double = 0
    /// Seconds since the start of the sit at which the meditator caught themselves drifting.
    var catchOffsets: [Double] = []
    var completed: Bool = false
    /// Stored raw so SwiftData migrates older sits without a schema version. Every sit saved
    /// before modes existed was a cyclic sigh, hence the default.
    var modeRawValue: String = SessionMode.cyclicSigh.rawValue
    /// The mode's settings when the sit began, e.g. a box timing's raw value. Empty for modes
    /// without settings, and for every sit saved before settings were recorded.
    var timing: String = ""
    /// The sit's interruptions, as parallel arrays (like `catchOffsets`) so older sits migrate
    /// without a schema version. Read and write them through `pauses`.
    var pauseOffsets: [Double] = []
    var pauseSeconds: [Double] = []
    var pauseCauses: [String] = []
    /// How the meditator felt just before and just after, as a `Mood` raw value (-3 to 3).
    /// Nil when not rated: ratings are optional, and older sits have none.
    var moodBefore: Int?
    var moodAfter: Int?
    /// A word or a line carved into the ring after the sit, in the meditator's own words. Empty
    /// for most sits: it's offered, never asked for.
    var note: String = ""
    /// The sit's own lasting ID, the same on every phone it syncs to. Optional rather than
    /// defaulted: a default would be evaluated once by a migration and shared by every older sit,
    /// so new sits get one when they're made and older ones are given theirs on launch
    /// (`SitIdentity.backfill`). Not `id`, which `@Model` already uses for the store's identifier.
    var uuid: UUID?

    var mode: SessionMode {
        SessionMode(rawValue: modeRawValue) ?? .default
    }

    init(startedAt: Date, plannedSeconds: Double, mode: SessionMode, timing: String?) {
        self.startedAt = startedAt
        self.plannedSeconds = plannedSeconds
        modeRawValue = mode.rawValue
        self.timing = timing ?? ""
        sitSeconds = 0
        catchOffsets = []
        completed = false
        uuid = UUID()
    }

    /// Every time the sit was paused, in order.
    var pauses: [SitPause] {
        get {
            let count = min(pauseOffsets.count, pauseSeconds.count)
            return (0..<count).map { i in
                SitPause(offset: pauseOffsets[i], seconds: pauseSeconds[i],
                         cause: i < pauseCauses.count ? PauseCause(stored: pauseCauses[i]) : .you)
            }
        }
        set {
            pauseOffsets = newValue.map(\.offset)
            pauseSeconds = newValue.map(\.seconds)
            pauseCauses = newValue.map(\.cause.rawValue)
        }
    }

    /// Sits shorter than this are treated as accidental starts and don't grow a ring.
    static let minimumSeconds = 20.0
    /// Sits shorter than this can be undone from their summary, in case they began by mistake.
    static let undoSeconds = 60.0

    /// Everything the sit holds, so it can be put back after it's undone.
    var snapshot: SitSnapshot {
        SitSnapshot(startedAt: startedAt, plannedSeconds: plannedSeconds, sitSeconds: sitSeconds,
                    catchOffsets: catchOffsets, completed: completed, mode: mode, timing: timing,
                    pauses: pauses, extraSeconds: extraSeconds, moodBefore: moodBefore, moodAfter: moodAfter,
                    note: note, uuid: uuid)
    }

    /// `group` is what the ring can be highlighted by on the tree it's drawn in.
    func ringSource(group: String?) -> RingSource {
        RingSource(date: startedAt,
                   minutes: sitSeconds / 60,
                   catchFractions: sitSeconds > 0 ? catchOffsets.map { $0 / sitSeconds } : [],
                   mode: mode,
                   group: group,
                   note: note)
    }
}

/// A sit's values, held outside the store so an undone sit can be redone.
struct SitSnapshot: Equatable {
    var startedAt: Date
    var plannedSeconds: Double
    var sitSeconds: Double
    var catchOffsets: [Double] = []
    var completed: Bool = false
    var mode: SessionMode
    var timing: String
    var pauses: [SitPause] = []
    var extraSeconds: Double = 0
    var moodBefore: Int?
    var moodAfter: Int?
    var note: String = ""
    /// The sit's ID, so a redone sit is the same sit. Nil only for a snapshot made by hand, whose
    /// sit gets a new one.
    var uuid: UUID?

    /// A new sit with these values, ready to insert.
    func makeSit() -> Sit {
        let sit = Sit(startedAt: startedAt, plannedSeconds: plannedSeconds, mode: mode, timing: timing)
        sit.sitSeconds = sitSeconds
        sit.catchOffsets = catchOffsets
        sit.completed = completed
        sit.pauses = pauses
        sit.extraSeconds = extraSeconds
        sit.moodBefore = moodBefore
        sit.moodAfter = moodAfter
        sit.note = note
        if let uuid { sit.uuid = uuid }
        return sit
    }
}
