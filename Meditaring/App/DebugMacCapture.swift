#if DEBUG && targetEnvironment(macCatalyst)
import UIKit

/// Debug builds on the Mac can stage and save their own window, for the App Store images
/// (`scripts/app-store-capture.sh mac`): a Mac window can't be captured from outside without
/// Screen Recording, and launched in the background the app never takes focus.
///
/// - `MEDITARING_DEBUG_WINDOW=1000x700` sizes the window, in the Mac's points.
/// - `MEDITARING_DEBUG_APPEARANCE=dark` (or `light`) sets the window's appearance, whatever the Mac's.
/// - `MEDITARING_DEBUG_SNAPSHOT=9` saves the window that many seconds after launch to
///   `snapshot.png` in the app's temporary folder, with any sheet or full-screen cover over it.
@MainActor
enum DebugMacCapture {
    static func start() {
        let env = ProcessInfo.processInfo.environment
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        if let size = env["MEDITARING_DEBUG_WINDOW"]?.split(separator: "x").compactMap({ Double($0) }), size.count == 2 {
            // Asked a moment after launch: a request made as the window first appears is ignored.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                for scene in scenes {
                    scene.requestGeometryUpdate(.Mac(systemFrame: CGRect(x: 60, y: 60, width: size[0], height: size[1])))
                }
            }
        }
        if let appearance = env["MEDITARING_DEBUG_APPEARANCE"] {
            let style: UIUserInterfaceStyle = appearance == "dark" ? .dark : .light
            for window in scenes.flatMap(\.windows) { window.overrideUserInterfaceStyle = style }
        }
        if let delay = env["MEDITARING_DEBUG_SNAPSHOT"].flatMap(Double.init) {
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { save(scenes) }
        }
    }

    /// The window, with each view controller presented over it drawn where it sits.
    private static func save(_ scenes: [UIWindowScene]) {
        guard let window = scenes.flatMap(\.windows).first(where: \.isKeyWindow) ?? scenes.first?.windows.first else { return }
        let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
            window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
            var shown = window.rootViewController?.presentedViewController
            while let controller = shown, let view = controller.view {
                view.drawHierarchy(in: view.convert(view.bounds, to: window), afterScreenUpdates: true)
                shown = controller.presentedViewController
            }
        }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("snapshot.png")
        try? image.pngData()?.write(to: url)
    }
}
#endif
