import SwiftData
import SwiftUI

@main
struct MeditaringApp: App {
    let container: ModelContainer

    init() {
        do {
            container = try ModelContainer(for: Sit.self)
        } catch {
            fatalError("Couldn't open the sit store: \(error)")
        }
        #if DEBUG
        SampleSits.seedIfConfigured(container)
        #endif
    }

    var body: some Scene {
        WindowGroup {
            HomeView()
        }
        .modelContainer(container)
    }
}
