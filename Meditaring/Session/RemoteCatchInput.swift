import MediaPlayer

/// Eyes-free catches that work even with the screen locked: pressing an AirPods stem, a wired
/// headset button, or the Lock Screen play/pause control all count as "I noticed, I'm back".
/// While the sit is paused, the same presses resume it instead.
@MainActor
final class RemoteCatchInput {
    private var registrations: [(MPRemoteCommand, Any)] = []

    private static let runningHint = "Press play/pause when you notice you've drifted"
    private static let pausedHint = "Paused. Press play to carry on"

    func activate(duration: Double, onPress: @escaping @MainActor @Sendable () -> Void) {
        let center = MPRemoteCommandCenter.shared()
        let commands = [center.togglePlayPauseCommand, center.playCommand, center.pauseCommand,
                        center.nextTrackCommand, center.previousTrackCommand]
        for command in commands {
            command.isEnabled = true
            registrations.append((command, Self.addTarget(to: command, onPress: onPress)))
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [
            MPMediaItemPropertyTitle: "Meditaring",
            MPMediaItemPropertyArtist: Self.runningHint,
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: 0.0,
            MPNowPlayingInfoPropertyPlaybackRate: 1.0,
        ]
    }

    /// Shows the Lock Screen as paused or playing, at the sit's current time.
    func setPaused(_ paused: Bool, elapsed: Double) {
        let center = MPNowPlayingInfoCenter.default()
        guard var info = center.nowPlayingInfo else { return }
        info[MPMediaItemPropertyArtist] = paused ? Self.pausedHint : Self.runningHint
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = elapsed
        info[MPNowPlayingInfoPropertyPlaybackRate] = paused ? 0.0 : 1.0
        center.nowPlayingInfo = info
    }

    func deactivate() {
        for (command, target) in registrations {
            command.removeTarget(target)
        }
        registrations = []
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
    }

    /// Nonisolated so the handler makes no assumption about which thread MediaPlayer calls it on.
    private nonisolated static func addTarget(to command: MPRemoteCommand,
                                              onPress: @escaping @MainActor @Sendable () -> Void) -> Any {
        command.addTarget { _ in
            Task { @MainActor in onPress() }
            return .success
        }
    }
}
