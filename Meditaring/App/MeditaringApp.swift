import os
import SwiftData
import SwiftUI

@main
struct MeditaringApp: App {
    let container: ModelContainer
    /// The opening ripple plays once per cold start, never when coming back from the background.
    @State private var showingLaunch = true

    init() {
        do {
            container = try SitStore.open()
        } catch {
            fatalError("Couldn't open the sit store: \(error)")
        }
        // Sits saved before 1.2 have no ID of their own yet. A failure here is tried again on the next launch.
        do {
            try SitIdentity.backfill(in: container.mainContext)
        } catch {
            Logger(subsystem: "com.sglavoie.meditaring", category: "store").error("Couldn't give older sits their IDs: \(error)")
        }
        // Settings follow the meditator through iCloud, in the builds whose sits do. The dev
        // variant has neither, so its settings stay on the device with its sample history.
        if SitStore.cloudKitContainer != nil { SettingsSync.startShared() }
        Typography.applySerifTitles()
        #if DEBUG
        SampleSits.seedIfConfigured(container)
        // For checking the sit's transitions without a finger on the glass:
        // MEDITARING_DEBUG_BEGIN=natural:3 asks for a sit as Siri would.
        if let begin = ProcessInfo.processInfo.environment["MEDITARING_DEBUG_BEGIN"] {
            let parts = begin.split(separator: ":").map(String.init)
            PendingSit.request(practice: parts.first, minutes: parts.count > 1 ? Int(parts[1]) : nil)
        }
        #endif
    }

    var body: some Scene {
        WindowGroup {
            ZStack {
                HomeView()
                if showingLaunch {
                    LaunchRippleOverlay { showingLaunch = false }
                }
            }
            // Atkinson Hyperlegible Next for any text that doesn't name its own font.
            .font(.sans(.body))
            // The moss, set as the tint so system controls, links and symbols take it too.
            .tint(Palette.accent)
            #if targetEnvironment(macCatalyst)
            .onAppear(perform: MacWindow.restrict)
            #if DEBUG
            .onAppear(perform: DebugMacCapture.start)
            #endif
            #endif
        }
        .modelContainer(container)
    }
}

#if targetEnvironment(macCatalyst)
/// The Mac's window: free to be any size from about a phone's up, so a tree and its lengths, a sit
/// and Settings always have room.
@MainActor
enum MacWindow {
    static let minimumSize = CGSize(width: 400, height: 640)

    static func restrict() {
        for case let scene as UIWindowScene in UIApplication.shared.connectedScenes {
            scene.sizeRestrictions?.minimumSize = minimumSize
        }
    }
}
#endif
