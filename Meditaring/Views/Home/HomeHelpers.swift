import SwiftUI

/// A year of sitting to tell, with the tree as it stood when the year came round.
struct YearShown: Identifiable {
    let year: YearOfRings
    let tree: TreeData
    var id: Int { year.number }
}

/// A sit held back while the phone is on silent: `start(true)` begins it with haptics only.
struct SilentSwitchOffer {
    let start: (Bool) -> Void
}

struct GuideTopic: Identifiable {
    var mode: SessionMode?
    var id: String { mode?.rawValue ?? "all" }
}

/// The trees a first drawing of home laid out (see `HomeView.firstTrees`).
final class FirstTrees {
    var trees: [TreeScope: TreeData] = [:]
    /// The sits they were laid out from.
    var prints: [SitPrint] = []
}
