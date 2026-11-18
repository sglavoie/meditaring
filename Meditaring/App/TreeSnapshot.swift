import SwiftUI
import WidgetKit

/// Hands the tree of all practice to the widgets: a picture of it in the shared container, and
/// its totals in the shared defaults. The widgets can't open the sit store, and drawing the tree
/// here keeps them exactly the tree the app shows.
@MainActor
enum TreeSnapshot {
    /// What was handed over last, so an unchanged tree isn't drawn and reloaded again. Empty at
    /// each launch, so the widgets' words are written again in the language the app starts in.
    private static var last: (rings: [TreeRing], summary: TreeSummary)?

    static func save(tree: TreeData?, lastSitAt: Date?) {
        guard let tree, let url = AppGroup.treeImageURL else { return }
        let summary = TreeSummary(
            sits: tree.total.sits,
            practiceTime: Format.practiceTime(minutes: tree.total.minutes),
            counts: "\(Format.count(tree.total.sits, .sit)) · \(Format.count(tree.total.returns, .return))",
            lastSitAt: lastSitAt)
        if let last, last.rings == tree.rings, last.summary == summary { return }
        let renderer = ImageRenderer(content: TreeRingView(rings: tree.rings, oneWood: true).frame(width: 320, height: 320))
        renderer.scale = 2
        guard let png = renderer.uiImage?.pngData() else { return }
        do {
            try png.write(to: url, options: .atomic)
            // StandBy's tree: the lifelike slice under the lamp, as the app shows it after dark.
            if let lampURL = AppGroup.treeLampImageURL, let lamp = lampImage(tree.rings) {
                try lamp.write(to: lampURL, options: .atomic)
            }
        } catch {
            return
        }
        summary.save()
        last = (tree.rings, summary)
        WidgetCenter.shared.reloadAllTimelines()
    }

    /// The tree as a slice of real wood in lamplight, on the night it sits in, with the pool of
    /// warm light beneath it. Transparent round it, so StandBy's black shows through.
    private static func lampImage(_ rings: [TreeRing]) -> Data? {
        let side = 360.0
        let view = ZStack {
            LampPool()
            TreeRingView(rings: rings, lifelike: true, castsShadow: false, oneWood: true)
                .overlay { WoodSheen(rings: rings, shape: .all) }
                .padding(side * 0.12)
        }
        .frame(width: side, height: side)
        .environment(\.colorScheme, .dark)
        .environment(\.woodLightFollowsTilt, false)
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        renderer.isOpaque = false
        return renderer.uiImage?.pngData()
    }
}
