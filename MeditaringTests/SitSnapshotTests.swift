import Foundation
import Testing
@testable import Meditaring

struct SitSnapshotTests {
    @Test func redoneSitMatchesTheOneUndone() {
        let sit = Sit(startedAt: Date(timeIntervalSince1970: 1_000_000), plannedSeconds: 330,
                      mode: .box, timing: "4-4-4-4")
        sit.sitSeconds = 512.5
        sit.extraSeconds = 182.5
        sit.catchOffsets = [40, 95.2, 210]
        sit.completed = true
        sit.pauses = [SitPause(offset: 60, seconds: 42, cause: .you),
                      SitPause(offset: 180.5, seconds: 300, cause: .interruption)]

        let snapshot = sit.snapshot
        #expect(snapshot.makeSit().snapshot == snapshot)
        #expect(snapshot.pauses.count == 2 && snapshot.pauses[1].cause == .interruption)
        #expect(snapshot.mode == .box && snapshot.timing == "4-4-4-4")
        #expect(snapshot.extraSeconds == 182.5)
    }

    @Test func aNewSitHasNoExtraTime() {
        let sit = Sit(startedAt: .now, plannedSeconds: 306, mode: .natural, timing: nil)
        #expect(sit.extraSeconds == 0)
        #expect(sit.snapshot.makeSit().extraSeconds == 0)
    }
}
