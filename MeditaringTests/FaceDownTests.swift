import Testing
@testable import Meditaring

struct FaceDownTests {
    /// Feeds readings ten times a second from `start`, returning each change and when it came.
    /// A change lands within one reading of when it was due.
    private func feed(_ detector: inout FaceDownDetector, z: Double, from start: Double, seconds: Double)
        -> [(time: Double, faceDown: Bool)] {
        var changes: [(Double, Bool)] = []
        for step in 0...Int(seconds * 10) {
            let time = start + Double(step) / 10
            if let change = detector.update(gravityZ: z, at: time) { changes.append((time, change)) }
        }
        return changes
    }

    @Test func faceUpStaysAudible() {
        var detector = FaceDownDetector()
        #expect(feed(&detector, z: -1, from: 0, seconds: 10).isEmpty)
        #expect(!detector.isFaceDown)
    }

    @Test func goesSilentOnceItHasLainFaceDownForASecond() {
        var detector = FaceDownDetector()
        let changes = feed(&detector, z: 0.98, from: 0, seconds: 3)
        #expect(changes.count == 1)
        #expect(changes.first?.faceDown == true)
        #expect(abs((changes.first?.time ?? 0) - FaceDownDetector.settleSeconds) <= 0.11)
    }

    @Test func aBriefFlipDoesNothing() {
        var detector = FaceDownDetector()
        #expect(feed(&detector, z: 0.98, from: 0, seconds: 0.6).isEmpty)
        #expect(feed(&detector, z: -1, from: 0.7, seconds: 1).isEmpty)
        #expect(!detector.isFaceDown)
    }

    @Test func soundReturnsSoonAfterItsPickedUp() {
        var detector = FaceDownDetector()
        _ = feed(&detector, z: 0.98, from: 0, seconds: 2)
        let changes = feed(&detector, z: -0.3, from: 3, seconds: 2)
        #expect(changes.count == 1)
        #expect(changes.first?.faceDown == false)
        #expect(abs((changes.first?.time ?? 0) - (3 + FaceDownDetector.liftSeconds)) <= 0.11)
    }

    @Test func aSlightTiltOnACushionStaysFaceDown() {
        var detector = FaceDownDetector()
        _ = feed(&detector, z: 0.98, from: 0, seconds: 2)
        // About 40° from flat: too steep to count as face down, not steep enough to count as picked up.
        #expect(feed(&detector, z: 0.75, from: 2.1, seconds: 10).isEmpty)
        #expect(detector.isFaceDown)
    }
}
