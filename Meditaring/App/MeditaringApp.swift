import SwiftData
import SwiftUI

@main
struct MeditaringApp: App {
    let container: ModelContainer

    init() {
        #if DEBUG
        if let sample = SampleSits.containerIfRequested() {
            container = sample
            return
        }
        #endif
        do {
            container = try ModelContainer(for: Sit.self)
        } catch {
            fatalError("Couldn't open the sit store: \(error)")
        }
    }

    var body: some Scene {
        WindowGroup {
            HomeView()
        }
        .modelContainer(container)
    }
}
