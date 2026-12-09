import AVFoundation

extension SessionAudio {
    func observeDisruptions() {
        let center = NotificationCenter.default
        // The system stops the engine for interruptions and route changes (AirPods removed);
        // restarting resumes from the same sample clock. Both also pause the sit, so the
        // meditator chooses when to carry on, and the interruption is recorded.
        observers.append(center.addObserver(forName: AVAudioSession.interruptionNotification,
                                            object: nil, queue: .main) { [weak self] note in
            let type = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
            MainActor.assumeIsolated {
                switch type {
                case AVAudioSession.InterruptionType.began.rawValue:
                    // Since iOS 16 the system no longer sends stale "app was suspended" notices,
                    // so every one that begins is a real interruption.
                    self?.onDisruption?(.interruption)
                case AVAudioSession.InterruptionType.ended.rawValue:
                    self?.restart()
                default:
                    break
                }
            }
        })
        observers.append(center.addObserver(forName: AVAudioSession.routeChangeNotification,
                                            object: nil, queue: .main) { [weak self] note in
            let reason = note.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt
            MainActor.assumeIsolated {
                self?.renderForRoute()
                guard reason == AVAudioSession.RouteChangeReason.oldDeviceUnavailable.rawValue else { return }
                self?.onDisruption?(.headphones)
            }
        })
        observers.append(center.addObserver(forName: .AVAudioEngineConfigurationChange,
                                            object: engine, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.restart() }
        })
    }

    func restart() {
        guard !engine.isRunning else { return }
        try? AVAudioSession.sharedInstance().setActive(true)
        try? engine.start()
    }
}
