import SwiftUI

/// Everything a tree can do beyond being looked at: up close, the last sit, sharing, and how
/// it works. Its label is the tree's own mark, so the menu reads as "this tree".
struct TreeMenu: View {
    let scope: TreeScope
    let data: TreeData
    let hasLastSit: Bool
    let explore: () -> Void
    let openLastSit: () -> Void
    let openKey: () -> Void
    let openGuide: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let hasSits = data.total.sits > 0
        Menu {
            if hasSits {
                Button("Explore this tree", systemImage: "plus.magnifyingglass") {
                    explore()
                }
            }
            if hasLastSit {
                Button("Last sit", systemImage: "clock.arrow.circlepath") { openLastSit() }
            }
            if hasSits {
                Section {
                    ShareLink(item: TreePosterFile(title: scope.title, data: data, shape: .of(scope.mode)),
                              preview: SharePreview("\(scope.title), as a print", image: PracticeMark.image(scope.mode, side: 60))) {
                        Label("Share as a print", systemImage: "photo.artframe")
                    }
                    ShareLink(item: TreeWallpaperFile(title: scope.title, data: data, shape: .of(scope.mode),
                                                      dark: colorScheme == .dark),
                              preview: SharePreview("\(scope.title), as a wallpaper", image: Image(systemName: "lock.iphone"))) {
                        Label("Save as a wallpaper", systemImage: "lock.iphone")
                    }
                }
            }
            Section {
                Button("Reading the wood", systemImage: "book.closed") { openKey() }
                Button(scope.mode.map { String(localized: "How \($0.titleInSentence) works", comment: "Home, the tree's menu: opens the practice's guide; the practice as named mid-sentence, 'How body scan works'") }
                       ?? String(localized: "How it works", comment: "Guide: its title on the tree of all practice, and the tree menu's button that opens it there"), systemImage: "questionmark.circle") {
                    openGuide()
                }
            }
        } label: {
            PracticeMark(mode: scope.mode)
                .frame(width: 22, height: 22)
                .accessibilityLabel("This tree")
        }
        .accessibilityLabel("This tree")
        .accessibilityHint("Explore it up close, open the last sit, share it, read the key to its wood, or see how it works.")
    }
}
