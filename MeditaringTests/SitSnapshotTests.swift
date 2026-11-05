import Foundation
import Testing
@testable import Meditaring

struct SitSnapshotTests {
    @Test func redoneSitMatchesTheOneUndone() {
        let sit = Sit(startedAt: Date(timeIntervalSince1970: 1_000_000), plannedSeconds: 330,
                      mode: .box, timing: "4-4-4-4")
        sit.sitSeconds = 312.5
        sit.catchOffsets = [40, 95.2, 210]
        sit.completed = true

        let snapshot = sit.snapshot
        #expect(snapshot.makeSit().snapshot == snapshot)
        #expect(snapshot.mode == .box && snapshot.timing == "4-4-4-4")
    }
}
