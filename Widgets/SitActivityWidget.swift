// Live Activities don't exist on the Mac, where ActivityKit is unavailable.
#if !targetEnvironment(macCatalyst)
import ActivityKit
import SwiftUI
import WidgetKit

/// The sit under way, on the Lock Screen and in the Dynamic Island: the practice, a thin gold
/// line filling towards the bell, and the time left. It's for a glance; the sit itself needs none.
struct SitActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: SitActivityAttributes.self) { context in
            HStack(spacing: 14) {
                Image(systemName: context.attributes.symbol)
                    .font(.sans(.title2))
                    .foregroundStyle(MarkColor.gold)
                VStack(alignment: .leading, spacing: 6) {
                    Text(context.attributes.practice)
                        .font(.serif(.headline))
                        .foregroundStyle(MarkColor.mist)
                    SitProgress(state: context.state)
                }
                Spacer(minLength: 8)
                SitTime(state: context.state)
                    .font(.sans(.title2, weight: .light))
                    .foregroundStyle(MarkColor.mist)
            }
            .padding(16)
            .activityBackgroundTint(MarkColor.night)
            .activitySystemActionForegroundColor(MarkColor.mist)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Image(systemName: context.attributes.symbol)
                        .font(.sans(.title2))
                        .foregroundStyle(MarkColor.gold)
                        .padding(.leading, 4)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    SitTime(state: context.state)
                        .font(.sans(.title3, weight: .light))
                        .padding(.trailing, 4)
                }
                DynamicIslandExpandedRegion(.center) {
                    Text(context.attributes.practice)
                        .font(.serif(.headline))
                }
                DynamicIslandExpandedRegion(.bottom) {
                    SitProgress(state: context.state)
                        .padding(.horizontal, 8)
                }
            } compactLeading: {
                Image(systemName: context.attributes.symbol)
                    .foregroundStyle(MarkColor.gold)
            } compactTrailing: {
                SitTime(state: context.state)
                    .frame(maxWidth: 52)
                    .monospacedDigit()
            } minimal: {
                Image(systemName: context.attributes.symbol)
                    .foregroundStyle(MarkColor.gold)
            }
            .keylineTint(MarkColor.gold)
        }
    }
}

/// Time left before the bell, counting down by itself; held while paused; counting up past it.
/// An open-ended sit has no bell, so its time sat counts up instead.
private struct SitTime: View {
    let state: SitActivityAttributes.ContentState

    var body: some View {
        switch state.phase {
        case .sitting where state.openEnded:
            Text(state.startedAt, style: .timer)
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
        case .sitting:
            Text(timerInterval: state.startedAt...state.bellAt, countsDown: true)
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
        case .paused:
            Text(Duration.seconds(state.remaining).formatted(.time(pattern: .minuteSecond)))
                .monospacedDigit()
                .opacity(0.6)
        case .overtime:
            Text(state.bellAt, style: .timer)
                .monospacedDigit()
                .multilineTextAlignment(.trailing)
        }
    }
}

private struct SitProgress: View {
    let state: SitActivityAttributes.ContentState

    var body: some View {
        switch state.phase {
        case .sitting where state.openEnded:
            Text("No bell")
                .font(.sans(.caption))
                .foregroundStyle(MarkColor.mist.opacity(0.7))
        case .sitting:
            ProgressView(timerInterval: state.startedAt...state.bellAt, countsDown: false) {
                EmptyView()
            } currentValueLabel: {
                EmptyView()
            }
            .tint(MarkColor.gold)
        case .paused:
            Text("Paused")
                .font(.sans(.caption))
                .foregroundStyle(MarkColor.mist.opacity(0.7))
        case .overtime:
            Text("Past the bell")
                .font(.sans(.caption))
                .foregroundStyle(MarkColor.mist.opacity(0.7))
        }
    }
}
#endif
