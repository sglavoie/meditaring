import SwiftData
import SwiftUI

@main
struct MeditaringApp: App {
    let container: ModelContainer
    /// The opening ripple plays once per cold start, never when coming back from the background.
    @State private var showingLaunch = true
    /// In full on the day's first cold start; a quick fade after that.
    @State private var fullLaunch = LaunchPolicy.thisLaunch()

    init() {
        do {
            container = try SitStore.open()
        } catch {
            fatalError("Couldn't open the sit store: \(error)")
        }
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
                    LaunchRippleOverlay(full: fullLaunch) { showingLaunch = false }
                }
            }
            // The moss, set as the tint so system controls, links and symbols take it too.
            .tint(Palette.accent)
        }
        .modelContainer(container)
    }
}
