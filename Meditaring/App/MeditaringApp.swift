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
        #if DEBUG
        SampleSits.seedIfConfigured(container)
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
        }
        .modelContainer(container)
    }
}
