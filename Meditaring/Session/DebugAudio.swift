import Foundation

/// Debug builds started with `MEDITARING_DEBUG_MUTE=1` make no sound at all, so the App Store images
/// can be staged on a Mac (`scripts/app-store-capture.sh mac`) without its sits playing aloud.
/// Release builds always play.
enum DebugAudio {
    #if DEBUG
    static let muted = ProcessInfo.processInfo.environment["MEDITARING_DEBUG_MUTE"] != nil
    #else
    static let muted = false
    #endif

    /// `volume`, or silence while muted.
    static func level(_ volume: Float) -> Float { muted ? 0 : volume }
}
