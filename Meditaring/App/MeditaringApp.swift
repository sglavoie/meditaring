import SwiftData
import SwiftUI

@main
struct MeditaringApp: App {
    var body: some Scene {
        WindowGroup {
            HomeView()
        }
        .modelContainer(for: Sit.self)
    }
}
