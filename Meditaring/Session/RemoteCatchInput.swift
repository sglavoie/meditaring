import MediaPlayer

/// Eyes-free catches that work even with the screen locked: pressing an AirPods stem, a wired
/// headset button, or the Lock Screen play/pause control all count as "I noticed, I'm back".
@MainActor
final class RemoteCatchInput {
    private var registrations: [(MPRemoteCommand, Any)] = []

    func activate(duration: Double, onCatch: @escaping @MainActor @Sendable () -> Void) {
        let center = MPRemoteCommandCenter.shared()
        let commands = [center.togglePlayPauseCommand, center.playCommand, center.pauseCommand,
                        center.nextTrackCommand, center.previousTrackCommand]
        for command in commands {
            command.isEnabled = true
            registrations.append((command, Self.addTarget(to: command, onCatch: onCatch)))
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [
            MPMediaItemPropertyTitle: "Meditaring",
            MPMediaItemPropertyArtist: "Press play/pause when you notice you've drifted",
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: 0.0,
            MPNowPlayingInfoPropertyPlaybackRate: 1.0,
        ]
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
                                              onCatch: @escaping @MainActor @Sendable () -> Void) -> Any {
        command.addTarget { _ in
            Task { @MainActor in onCatch() }
            return .success
        }
    }
}
