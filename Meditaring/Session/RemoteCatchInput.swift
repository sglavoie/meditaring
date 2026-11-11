import MediaPlayer

/// Eyes-free catches that work even with the screen locked: pressing an AirPods stem, a wired
/// headset button, or the Lock Screen play/pause control all count as "I noticed, I'm back".
/// While the sit is paused, the same presses resume it instead.
@MainActor
final class RemoteCatchInput {
    private var registrations: [(MPRemoteCommand, Any)] = []
    /// What the Lock Screen says while the sit runs; it changes once the sit carries on past the bell.
    private var runningHint = RemoteCatchInput.sittingHint

    private static var sittingHint: String { String(localized: "Press play/pause when you notice you've drifted", comment: "Lock Screen and Control Center, while a sit plays: how to mark a return with the headphones' or Lock Screen's play button") }
    private static var overtimeHint: String { String(localized: "Time is up. Breathe naturally, sit as long as you like", comment: "Lock Screen and Control Center, while a sit plays: the sit carries on past its bell") }
    private static var pausedHint: String { String(localized: "Paused. Press play to carry on", comment: "Lock Screen and Control Center, while a sit plays: the sit is paused") }

    /// Nil `duration` is an open-ended sit: the Lock Screen counts up with no end.
    func activate(duration: Double?, onPress: @escaping @MainActor @Sendable () -> Void) {
        runningHint = Self.sittingHint
        let center = MPRemoteCommandCenter.shared()
        let commands = [center.togglePlayPauseCommand, center.playCommand, center.pauseCommand,
                        center.nextTrackCommand, center.previousTrackCommand]
        for command in commands {
            command.isEnabled = true
            registrations.append((command, Self.addTarget(to: command, onPress: onPress)))
        }
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: "Meditaring",
            MPMediaItemPropertyArtist: Self.sittingHint,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: 0.0,
            MPNowPlayingInfoPropertyPlaybackRate: 1.0,
        ]
        if let duration { info[MPMediaItemPropertyPlaybackDuration] = duration }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
    }

    /// Shows the Lock Screen as paused or playing, at the sit's current time.
    func setPaused(_ paused: Bool, elapsed: Double) {
        let center = MPNowPlayingInfoCenter.default()
        guard var info = center.nowPlayingInfo else { return }
        info[MPMediaItemPropertyArtist] = paused ? Self.pausedHint : runningHint
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = elapsed
        info[MPNowPlayingInfoPropertyPlaybackRate] = paused ? 0.0 : 1.0
        center.nowPlayingInfo = info
    }

    /// The bell has rung and the sit carries on: the Lock Screen counts up with no end.
    func enterOvertime(elapsed: Double) {
        runningHint = Self.overtimeHint
        let center = MPNowPlayingInfoCenter.default()
        guard var info = center.nowPlayingInfo else { return }
        info[MPMediaItemPropertyArtist] = runningHint
        info[MPMediaItemPropertyPlaybackDuration] = nil
        info[MPNowPlayingInfoPropertyElapsedPlaybackTime] = elapsed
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
