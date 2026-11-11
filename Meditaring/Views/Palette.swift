import CoreText
import SwiftUI

/// The app's own colours, Moss & Linen: what a tree grows among rather than the night sky.
/// Light is undyed linen; dark is the forest floor, the launch screen's colour. Moss is the accent
/// (`AccentColor`), with clay and honey for warmth.
enum Palette {
    /// Behind every screen.
    static let background = Color("AppBackground")
    /// Cards and form rows, one step off the background.
    static let surface = Color("AppSurface")
    /// The sit screen stays dark whatever the system appearance: a step below the forest floor,
    /// near black, with only the moss's warmth left in it.
    static let night = Color(red: 0x10 / 255, green: 0x14 / 255, blue: 0x0F / 255)
    /// Moss: deep by day, young after dark. Read straight from the asset, since `Color.accentColor`
    /// came out as the system blue despite `NSAccentColorName`.
    static let accent = Color("AccentColor")
    /// Text and symbols on the accent: white on the deep moss by day, peat on the young moss after dark.
    static let onAccent = Color("OnAccent")
    /// The slide to begin's knob: honey on the deep moss by day; after dark the track is pale, so
    /// it turns a deep burnt honey to stand out from it.
    static let slideKnob = Color("SlideKnob")
    /// The chevron on the knob.
    static let slideKnobInk = Color("SlideKnobInk")
    /// Behind a summary after dark: paper under a lamp, so the end of an evening sit doesn't
    /// come up in daylight glare.
    static let lamplight = Color(red: 0.15, green: 0.12, blue: 0.095)

    // Each warm colour means one thing. Moss (`accent`) is what can be pressed. Gold is the sit
    // happening now: the slide's fill as it begins, a return's ripple, the breath light, the ring
    // growing on the summary and today's place set round the bark. A ring picked to look at is
    // marked in ink instead (`pickInk` over `pickPaper`), like a pencil line on a specimen, so a
    // ring tapped never reads as a ring just grown. The honey knob is the hand on the slide.

    /// Gold on wood and paper, where the pale gold would vanish into pale ash.
    static let now = Color(red: 0.96, green: 0.66, blue: 0.20)
    /// The same gold at its palest, the mark's own, on the night and on moss.
    static let nowPale = MarkColor.gold
    /// The line round a ring picked to look at, and the label beside it.
    static let pickInk = Color(red: 0.30, green: 0.20, blue: 0.13)
    /// The light edge inside the ink, so the line reads on dark heartwood as on pale sapwood.
    static let pickPaper = MarkColor.paper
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

extension Font {
    /// The serif at a text style's size, with old-style figures that sit among the letters like
    /// a book's, rather than standing tall like a table's.
    static func oldStyle(_ style: UIFont.TextStyle) -> Font {
        let base = UIFontDescriptor.preferredFontDescriptor(withTextStyle: style)
        let serif = base.withDesign(.serif) ?? base
        let figures = serif.addingAttributes([.featureSettings: [[
            UIFontDescriptor.FeatureKey.type: kNumberCaseType,
            UIFontDescriptor.FeatureKey.selector: kLowerCaseNumbersSelector,
        ]]])
        return Font(UIFont(descriptor: figures, size: 0))
    }
}

/// The app's titles are set in the serif, as the trees' names and the summary are, so a settings
/// sheet or a guide reads as part of the same book rather than a stock screen.
enum Typography {
    /// Every navigation bar's titles, large and inline, in the serif at the system's sizes and
    /// weights, still following Dynamic Type.
    @MainActor
    static func applySerifTitles() {
        // Only the fonts: the bars keep the system's own backgrounds and materials.
        let bar = UINavigationBar.appearance()
        bar.titleTextAttributes = [.font: serif(.headline, weight: .semibold)]
        bar.largeTitleTextAttributes = [.font: serif(.largeTitle, weight: .regular)]
    }

    static func serif(_ style: UIFont.TextStyle, weight: UIFont.Weight) -> UIFont {
        let base = UIFontDescriptor.preferredFontDescriptor(withTextStyle: style)
            .addingAttributes([.traits: [UIFontDescriptor.TraitKey.weight: weight]])
        return UIFont(descriptor: base.withDesign(.serif) ?? base, size: 0)
    }
}

extension View {
    /// An inline title that may run long once translated, "Box breathing settings": it wraps to a
    /// second line instead of being cut off. Still the screen's navigation title for VoiceOver.
    func wrappingInlineTitle(_ title: String) -> some View {
        navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(title)
                        .font(Font(Typography.serif(.headline, weight: .semibold)))
                        .lineLimit(2)
                        .minimumScaleFactor(0.7)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                }
            }
    }
}
