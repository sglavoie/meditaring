import Foundation
import os
#if !targetEnvironment(macCatalyst)
import ActivityKit

/// Keeps the sit's Live Activity in step with the sit: counting down to the bell, held while
/// paused, counting up past it. Turned off for the app in Settings, it simply does nothing.
@MainActor
final class SitLiveActivity {
    private var activity: Activity<SitActivityAttributes>?
    private static let log = Logger(subsystem: "com.sglavoie.meditaring", category: "live-activity")

    /// Nil `total` is an open-ended sit, whose time counts up.
    func start(practice: String, symbol: String, elapsed: Double, total: Double?) {
        end()
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            Self.log.info("Live Activities are off for the app")
            return
        }
        let attributes = SitActivityAttributes(practice: practice, symbol: symbol)
        do {
            activity = try Activity.request(attributes: attributes,
                                            content: content(.sitting, elapsed: elapsed, total: total))
        } catch {
            Self.log.error("Couldn't start the sit's Live Activity: \(error)")
        }
    }

    func sitting(elapsed: Double, total: Double?) { update(.sitting, elapsed: elapsed, total: total) }
    func paused(elapsed: Double, total: Double?) { update(.paused, elapsed: elapsed, total: total) }
    func overtime(elapsed: Double, total: Double) { update(.overtime, elapsed: elapsed, total: total) }

    func end() {
        guard let id = activity?.id else { return }
        activity = nil
        Task.detached { await Self.find(id)?.end(nil, dismissalPolicy: .immediate) }
    }

    private func update(_ phase: SitActivityAttributes.ContentState.Phase, elapsed: Double, total: Double?) {
        guard let id = activity?.id else { return }
        let content = content(phase, elapsed: elapsed, total: total)
        Task.detached { await Self.find(id)?.update(content) }
    }

    /// Found again by its id: an activity can't be handed to another task.
    nonisolated private static func find(_ id: String) -> Activity<SitActivityAttributes>? {
        Activity<SitActivityAttributes>.activities.first { $0.id == id }
    }

    private func content(_ phase: SitActivityAttributes.ContentState.Phase, elapsed: Double,
                         total: Double?) -> ActivityContent<SitActivityAttributes.ContentState> {
        let now = Date.now
        guard let total else {
            let startedAt = now.addingTimeInterval(-elapsed)
            let state = SitActivityAttributes.ContentState(phase: phase, startedAt: startedAt, bellAt: startedAt,
                                                           remaining: elapsed, openEnded: true)
            return ActivityContent(state: state, staleDate: nil)
        }
        let bellAt = now.addingTimeInterval(total - elapsed)
        let state = SitActivityAttributes.ContentState(phase: phase, startedAt: bellAt.addingTimeInterval(-total),
                                                       bellAt: bellAt, remaining: max(0, total - elapsed))
        return ActivityContent(state: state, staleDate: nil)
    }
}
#else
/// The Mac has no Live Activities, so a sit there keeps none.
@MainActor
final class SitLiveActivity {
    func start(practice: String, symbol: String, elapsed: Double, total: Double?) {}
    func sitting(elapsed: Double, total: Double?) {}
    func paused(elapsed: Double, total: Double?) {}
    func overtime(elapsed: Double, total: Double) {}
    func end() {}
}
#endif
