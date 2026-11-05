import SwiftUI

/// The app's own surfaces, softer than the system's pure white and black.
/// Light is a warm paper drawn from the faded wood; dark is the mark's night, the launch screen's colour.
enum Palette {
    /// Behind every screen.
    static let background = Color("AppBackground")
    /// Cards and form rows, one step off the background.
    static let surface = Color("AppSurface")
    /// The sit screen stays dark whatever the system appearance, on the same night as the launch screen.
    static let night = MarkColor.night
}

/// A `Form` on the app's background, its rows on the app's surface.
struct PaletteForm<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        Form { content.listRowBackground(Palette.surface) }
            .scrollContentBackground(.hidden)
            .background(Palette.background.ignoresSafeArea())
    }
}

/// A `List` on the app's background, its rows on the app's surface.
struct PaletteList<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        List { content.listRowBackground(Palette.surface) }
            .scrollContentBackground(.hidden)
            .background(Palette.background.ignoresSafeArea())
    }
}
