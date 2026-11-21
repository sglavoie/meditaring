import SwiftUI

#if DEBUG
/// Drives the trees without a finger on the glass, for checking their animations from a script:
/// MEDITARING_DEBUG_TREE="2:select=0,4:replay,9:highlight=box,12:page=box" (seconds after launch;
/// `select` counts rings in from the outside; `explore`, then `zoom=6` and `loupe`, look up close;
/// `open=settings` opens settings, guide, practice, sit, key, stats or intro; `slide` slides the
/// page's knob to the end, as a thumb would, and so begins its sit).
enum DebugTree {
    enum Step {
        case select(Int), replay, highlight(String?), page(String), slide
        /// Opens the page's tree up close; then zooms in on the ring picked, or shows the magnifier over it.
        case explore, zoom(Double), loupe
    }

    static let step = Notification.Name("debugTreeStep")

    @MainActor
    static func run(page: (String) -> Void, open: (String) -> Void) async {
        guard let script = ProcessInfo.processInfo.environment["MEDITARING_DEBUG_TREE"] else { return }
        var clock = 0.0
        for item in script.split(separator: ",") {
            let parts = item.split(separator: ":", maxSplits: 1).map(String.init)
            guard parts.count == 2, let at = Double(parts[0]) else { continue }
            try? await Task.sleep(for: .seconds(max(0, at - clock)))
            clock = at
            let action = parts[1].split(separator: "=", maxSplits: 1).map(String.init)
            let arg = action.count > 1 ? action[1] : nil
            switch action[0] {
            case "select": NotificationCenter.default.post(name: step, object: Step.select(Int(arg ?? "0") ?? 0))
            case "replay": NotificationCenter.default.post(name: step, object: Step.replay)
            case "highlight": NotificationCenter.default.post(name: step, object: Step.highlight(arg))
            case "page": withAnimation { page(arg ?? "all") }
            case "explore": NotificationCenter.default.post(name: step, object: Step.explore)
            case "zoom": NotificationCenter.default.post(name: step, object: Step.zoom(Double(arg ?? "4") ?? 4))
            case "loupe": NotificationCenter.default.post(name: step, object: Step.loupe)
            case "slide": NotificationCenter.default.post(name: step, object: Step.slide)
            case "open": open(arg ?? "")
            default: break
            }
        }
    }
}
#endif
