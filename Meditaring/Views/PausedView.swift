import SwiftUI

/// Shown while a sit is paused. Unlike the sit screen it's meant to be looked at: the eyes are
/// open anyway to deal with whatever interrupted, and this is where a sit is ended on purpose.
struct PausedView: View {
    let session: SessionController
    let cause: PauseCause

    var body: some View {
        VStack(spacing: 16) {
            Spacer()
            Text("Paused")
                .font(.serif(.largeTitle, weight: .light))
            Text(Duration.seconds(session.pauseElapsed).formatted(.time(pattern: .minuteSecond)))
                .font(.sans(.title2, weight: .light))
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .contentTransition(.numericText())
            Text(context)
                .font(.sans(.subheadline))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
            Spacer()
            VStack(spacing: 14) {
                Button(action: session.resume) {
                    Text("Resume").frame(maxWidth: .infinity)
                }
                .buttonStyle(.wood)
                .keyboardShortcut(.defaultAction)
                .accessibilityHint("Carries on the sit where it left off.")
                Button(action: session.end) {
                    Text("End sit").frame(maxWidth: .infinity)
                }
                .buttonStyle(.woodQuiet)
                .accessibilityHint("Ends the sit and keeps what you sat.")
                Text("Or press play on your headphones to resume. A sit paused for 30 minutes ends on its own and is kept.")
                    .font(.sans(.footnote))
                    .foregroundStyle(.tertiary)
                    .multilineTextAlignment(.center)
                    .padding(.top, 4)
            }
            .controlWidth()
            .padding(.horizontal, 32)
            .padding(.bottom, 24)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Palette.night.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        // VoiceOver's two-finger double-tap, the usual play/pause.
        .accessibilityAction(.magicTap) { session.resume() }
    }

    private var context: String {
        let extra = session.extraSeconds
        let sat = extra > 0
            ? String(localized: "Time is up. \(Format.sitLength(seconds: session.elapsed)) sat so far, \(Format.sitLength(seconds: extra)) of it extra", comment: "The paused screen: paused after the bell, e.g. 'Time is up. 12 min sat so far, 2 min of it extra'")
            : String(localized: "\(Format.sitLength(seconds: session.elapsed)) sat so far", comment: "The paused screen: how long the sit has lasted, e.g. '4 min sat so far'")
        switch cause {
        case .you: return sat
        case .interruption: return String(localized: "Interrupted by a call or Siri. \(sat).", comment: "The paused screen: a call or Siri paused the sit; then how long it has lasted ('4 min sat so far')")
        case .headphones: return String(localized: "Your headphones disconnected. \(sat).", comment: "The paused screen: the headphones disconnected; then how long it has lasted ('4 min sat so far')")
        }
    }
}
