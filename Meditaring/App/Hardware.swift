import CoreHaptics
import Foundation
import UIKit

/// What this device has that a sit on an iPhone counts on. An iPad has no Taptic Engine, and a
/// Mac has neither one nor a motion sensor, nor icons to change; settings that need one are left
/// out there, and a choice synced from an iPhone that needs one is read as the nearest that works.
///
/// The simulator has no haptics or accelerometer either, but an iPhone simulator is taken for an
/// iPhone, so it shows what an iPhone does.
enum Hardware {
    /// Running on a Mac, built for it (Mac Catalyst) or as the iPad app.
    static let isMac = ProcessInfo.processInfo.isMacCatalystApp || ProcessInfo.processInfo.isiOSAppOnMac

    /// An iPad, not the iPad app on a Mac.
    @MainActor static var isPad: Bool { !isMac && UIDevice.current.userInterfaceIdiom == .pad }

    /// Whether the device can tap the breath: every iPhone, and nothing else today. An iPhone
    /// simulator counts as an iPhone.
    static let hasHaptics: Bool = {
        if isMac { return false }
        if CHHapticEngine.capabilitiesForHardware().supportsHaptics { return true }
        #if targetEnvironment(simulator)
        return ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"]?.hasPrefix("iPhone") ?? false
        #else
        return false
        #endif
    }()

    /// Whether the device can tell how it lies, for face down and picking it up after the bell.
    static var hasMotion: Bool { !isMac }

    /// Whether the app's icon can follow the seasons.
    @MainActor static var changesIcon: Bool { !isMac && UIApplication.shared.supportsAlternateIcons }
}
