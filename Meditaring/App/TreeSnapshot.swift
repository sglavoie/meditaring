import SwiftUI
import WidgetKit

/// Hands the tree of all practice to the widgets: a picture of it in the shared container, and
/// its totals in the shared defaults. The widgets can't open the sit store, and drawing the tree
/// here keeps them exactly the tree the app shows.
@MainActor
enum TreeSnapshot {
    /// What was handed over last, so an unchanged tree isn't drawn and reloaded again.
    private static var last: (rings: [TreeRing], summary: TreeSummary)?

    static func save(tree: TreeData?, lastSitAt: Date?) {
        guard let tree, let url = AppGroup.treeImageURL else { return }
        let summary = TreeSummary(
            sits: tree.total.sits,
            practiceTime: Format.practiceTime(minutes: tree.total.minutes),
            counts: "\(Format.count(tree.total.sits, "sit")) · \(Format.count(tree.total.returns, "return"))",
            lastSitAt: lastSitAt)
        if let last, last.rings == tree.rings, last.summary == summary { return }
        let renderer = ImageRenderer(content: TreeRingView(rings: tree.rings).frame(width: 320, height: 320))
        renderer.scale = 2
        guard let png = renderer.uiImage?.pngData() else { return }
        do {
            try png.write(to: url, options: .atomic)
        } catch {
            return
        }
        summary.save()
        last = (tree.rings, summary)
        WidgetCenter.shared.reloadAllTimelines()
    }
}
