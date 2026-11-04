#if DEBUG
import Foundation
import SwiftData

/// Six weeks of varied sits, to see the trees without sitting for weeks. Launch with
/// `-seedSampleSits`: the app then runs on an in-memory store, so real sits are never touched.
@MainActor
enum SampleSits {
    static let launchArgument = "-seedSampleSits"

    static func containerIfRequested() -> ModelContainer? {
        guard CommandLine.arguments.contains(launchArgument),
              let container = try? ModelContainer(for: Sit.self,
                                                  configurations: ModelConfiguration(isStoredInMemoryOnly: true))
        else { return nil }
        insert(into: container.mainContext)
        return container
    }

    private static func insert(into context: ModelContext) {
        let day = 86_400.0
        let start = Date.now.addingTimeInterval(-42 * day)
        let timings = ["4,4,4,4", "4,4,4,4", "4,7,8,0"]
        for i in 0..<42 where i % 9 != 4 {
            let mode = SessionMode.allCases[(i * 7 + i / 5) % SessionMode.allCases.count]
            let minutes = Double([3, 5, 5, 10, 15][i % 5])
            let sit = Sit(startedAt: start.addingTimeInterval(Double(i) * day + 7 * 3_600),
                          plannedSeconds: minutes * 60, mode: mode,
                          timing: mode == .box ? timings[i % timings.count] : nil)
            sit.sitSeconds = minutes * 60
            sit.catchOffsets = (0..<(i % 5)).map { Double($0 + 1) * minutes * 60 / Double(i % 5 + 1) }
            sit.completed = true
            context.insert(sit)
        }
        try? context.save()
    }
}
#endif
