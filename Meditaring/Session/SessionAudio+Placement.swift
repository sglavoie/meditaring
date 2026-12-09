import AVFoundation
import CoreAudio

extension SessionAudio {
    /// Built outside the main actor so the render block isn't main-actor isolated:
    /// it runs on the real-time audio thread.
    private nonisolated static func makeSourceNode(format: AVAudioFormat, voice: CueVoice) -> AVAudioSourceNode {
        AVAudioSourceNode(format: format) { _, _, frameCount, audioBufferList in
            voice.render(frameCount: Int(frameCount), into: UnsafeMutableAudioBufferListPointer(audioBufferList))
            return noErr
        }
    }

    /// The whole sit from one node, as one mono mix: on a speaker, or silent.
    func playUnplaced(_ cues: CueVoice, format: AVAudioFormat) {
        let node = Self.makeSourceNode(format: format, voice: cues)
        engine.attach(node)
        engine.connect(node, to: engine.mainMixerNode, format: format)
        DebugSoundtrack.record(node)
    }

    /// Takes the placed parts out again.
    func unplace() {
        head?.stop()
        head = nil
        stemNodes.forEach(engine.detach)
        stemNodes = []
        if let environment { engine.detach(environment) }
        environment = nil
    }

    /// One node per part of the sit, each placed around the listener in an environment that
    /// renders them for headphones, with a little of a room's reverb for the bells.
    func placeAround(voice: CueVoice, format: AVAudioFormat, background: BackgroundSound.Kind) throws {
        guard let stereo = AVAudioFormat(standardFormatWithSampleRate: format.sampleRate, channels: 2) else {
            throw CocoaError(.featureUnsupported)
        }
        let environment = AVAudioEnvironmentNode()
        environment.reverbParameters.enable = true
        environment.reverbParameters.loadFactoryReverbPreset(.mediumRoom)
        environment.reverbParameters.level = -6
        // Every part is placed at the same distance, the reference one, so none is quieter for it.
        environment.distanceAttenuationParameters.referenceDistance = 1
        environment.distanceAttenuationParameters.rolloffFactor = 0
        engine.attach(environment)
        engine.connect(environment, to: engine.mainMixerNode, format: stereo)
        let splitter = StemSplitter(voice: voice)
        stemNodes = SitStem.allCases.map { stem in
            let node = Self.makeStemNode(format: format, splitter: splitter, stem: stem)
            engine.attach(node)
            engine.connect(node, to: environment, format: format)
            node.position = SpatialSound.position(stem, background: background)
            node.reverbBlend = SpatialSound.reverbBlend(stem)
            return node
        }
        self.environment = environment
        self.background = background
        renderForRoute()
    }

    /// Places the parts for headphones, or plays them unplaced on a speaker, as the route is now:
    /// headphones may be taken off, or put on, partway through.
    func renderForRoute() {
        guard environment != nil else { return }
        let placed = SpatialSound.headphonesConnected()
        for (stem, node) in zip(SitStem.allCases, stemNodes) {
            node.renderingAlgorithm = .HRTFHQ
            node.sourceMode = placed && SpatialSound.isPlaced(stem, background: background) ? .pointSource : .bypass
            node.reverbBlend = placed ? SpatialSound.reverbBlend(stem) : 0
        }
    }

    private nonisolated static func makeStemNode(format: AVAudioFormat, splitter: StemSplitter, stem: SitStem) -> AVAudioSourceNode {
        AVAudioSourceNode(format: format) { _, _, frameCount, audioBufferList in
            let buffers = UnsafeMutableAudioBufferListPointer(audioBufferList)
            guard let out = buffers.first?.mData?.assumingMemoryBound(to: Float.self) else { return noErr }
            splitter.pull(stem, frameCount: Int(frameCount), into: out)
            return noErr
        }
    }
}
