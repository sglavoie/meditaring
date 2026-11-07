import Foundation
import Testing
@testable import Meditaring

/// The few moments made to be felt: the sunset as a sit begins, the app's one key, the grain under
/// the slide, the hints told once, the year come round and the icon that follows the seasons.
struct MomentsTests {
    var calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    func date(_ year: Int, _ month: Int, _ day: Int, hour: Int = 9) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour))!
    }

    func record(_ date: Date, minutes: Double = 10, returns: Int = 2, mode: SessionMode = .natural) -> SitRecord {
        SitRecord(date: date, seconds: minutes * 60, returns: returns, mode: mode, completed: true)
    }

    // MARK: Sunset

    @Test func theLightSinksWestwardWarmsAndGoesOut() {
        let noon = (x: 0.5, y: 0.18, warmth: 0.0)
        let up = Sunset.source(from: noon, by: 0)
        #expect(up.x == 0.5 && up.y == 0.18 && up.strength == 1)
        let half = Sunset.source(from: noon, by: 0.5)
        let down = Sunset.source(from: noon, by: 1)
        #expect(half.y > up.y && down.y > half.y && down.y > 1)
        #expect(down.x > 0.9 && down.warmth == 1 && down.strength == 0)
        #expect(half.warmth > 0.5)
        #expect(Sunset.dusk(0) == 0 && Sunset.dusk(1) > Sunset.dusk(0.5))
    }

    @Test func aRisingLightComesUpFromTheEast() {
        let low = Sunset.source(from: (x: 0.5, y: 0.2, warmth: 0), by: 1, rising: true)
        #expect(low.x < 0.1)
    }

}
