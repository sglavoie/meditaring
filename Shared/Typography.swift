import CoreText
import SwiftUI
import UIKit

/// Meditaring's two typefaces, bundled in `Shared/Fonts` and listed in each target's `UIAppFonts`.
///
/// Literata, the serif, is the app's voice: titles, specimen labels, the wood's controls and your
/// own words. Atkinson Hyperlegible Next, the sans, explains: instructions, notes and plain rows.
/// Both are variable fonts. Weights come from their `wght` axis, and CoreText sets Literata's
/// optical size (`opsz`, 7 to 72) to the point size by itself, so a 34 pt title gets the fine
/// display cut and a footnote the sturdy text cut, the way New York did.
enum Typeface {
    static let serif = "Literata"
    static let sans = "Atkinson Hyperlegible Next"
}

extension Font {
    /// The serif at a text style's size, following Dynamic Type. A headline is semibold, as the
    /// system's is; everything else is regular unless a weight is given.
    static func serif(_ style: TextStyle, weight: Weight? = nil) -> Font {
        styled(Typeface.serif, style, weight)
    }

    /// The sans at a text style's size, following Dynamic Type.
    static func sans(_ style: TextStyle, weight: Weight? = nil) -> Font {
        styled(Typeface.sans, style, weight)
    }

    /// The serif at a fixed size, for a picture rendered at its own scale (a print, a ring's carving).
    static func serif(fixedSize: CGFloat, weight: Weight = .regular) -> Font {
        .custom(Typeface.serif, fixedSize: fixedSize).weight(weight)
    }

    /// The sans at a fixed size, for a picture rendered at its own scale.
    static func sans(fixedSize: CGFloat, weight: Weight = .regular) -> Font {
        .custom(Typeface.sans, fixedSize: fixedSize).weight(weight)
    }

    /// The serif with old-style figures, which sit among the letters like a book's rather than
    /// standing tall like a table's. SwiftUI has no modifier for the figures' style, so this is
    /// built as a `UIFont` with the feature on, at the size `dynamicTypeSize` gives the style:
    /// use `oldStyleFont(_:italic:)`, which passes the view's own. Italic is asked for here, since
    /// `Text.italic()` can't be relied on to find the italic face of a font built this way.
    static func oldStyle(_ style: TextStyle, italic: Bool = false, dynamicTypeSize: DynamicTypeSize) -> Font {
        let font = UIFont.typeface(
            Typeface.serif, style.uiKit, weight: .regular, italic: italic,
            traits: UITraitCollection(preferredContentSizeCategory: UIContentSizeCategory(dynamicTypeSize)),
            features: [[
                UIFontDescriptor.FeatureKey.type: kNumberCaseType,
                UIFontDescriptor.FeatureKey.selector: kLowerCaseNumbersSelector,
            ]]
        )
        return Font(font)
    }

    private static func styled(_ name: String, _ style: TextStyle, _ weight: Weight?) -> Font {
        .custom(name, size: style.defaultSize, relativeTo: style)
            .weight(weight ?? (style == .headline ? .semibold : .regular))
    }
}

extension View {
    /// A form section's header, in the serif. One place to tune it, since naming a font replaces
    /// the size and weight the form would have given the header itself.
    func sectionTitle() -> some View {
        font(.serif(.subheadline, weight: .semibold))
    }

    /// The serif with old-style figures (`Font.oldStyle`) at this view's Dynamic Type size, so it
    /// grows with the text around it.
    func oldStyleFont(_ style: Font.TextStyle, italic: Bool = false) -> some View {
        modifier(OldStyleFont(style: style, italic: italic))
    }
}

private struct OldStyleFont: ViewModifier {
    let style: Font.TextStyle
    let italic: Bool
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    func body(content: Content) -> some View {
        content.font(.oldStyle(style, italic: italic, dynamicTypeSize: dynamicTypeSize))
    }
}

extension UIFont {
    /// One of the app's typefaces as a `UIFont`, for UIKit (the navigation bars) and for features
    /// SwiftUI can't ask for. Its size is the style's at `traits`' text size (the current one when
    /// nil), and its optical size is set to match, since an explicit variation replaces CoreText's own.
    static func typeface(
        _ family: String, _ style: UIFont.TextStyle, weight: UIFont.Weight, italic: Bool = false,
        traits: UITraitCollection? = nil, features: [[UIFontDescriptor.FeatureKey: Int]] = []
    ) -> UIFont {
        let base = UIFont.preferredFont(
            forTextStyle: style, compatibleWith: UITraitCollection(preferredContentSizeCategory: .large)
        ).pointSize
        let size = UIFontMetrics(forTextStyle: style).scaledValue(for: base, compatibleWith: traits)
        var attributes: [UIFontDescriptor.AttributeName: Any] = [
            .family: family,
            UIFontDescriptor.AttributeName(rawValue: kCTFontVariationAttribute as String): [
                Axis.weight: weight.axisValue,
                Axis.opticalSize: size,
            ],
        ]
        if italic { attributes[.traits] = [UIFontDescriptor.TraitKey.symbolic: UIFontDescriptor.SymbolicTraits.traitItalic.rawValue] }
        if !features.isEmpty { attributes[.featureSettings] = features }
        return UIFont(descriptor: UIFontDescriptor(fontAttributes: attributes), size: size)
    }

    /// OpenType axis tags as CoreText's numeric identifiers.
    private enum Axis {
        static let weight = 0x7767_6874 // 'wght'
        static let opticalSize = 0x6F70_737A // 'opsz'
    }
}

private extension UIFont.Weight {
    /// The `wght` value for this weight, on the usual 100 to 900 scale.
    var axisValue: CGFloat {
        switch self {
        case .ultraLight, .thin: 200
        case .light: 300
        case .medium: 500
        case .semibold: 600
        case .bold: 700
        case .heavy: 800
        case .black: 900
        default: 400
        }
    }
}

extension Font.TextStyle {
    /// The style's size at the default text size, as iOS sets the system font.
    var defaultSize: CGFloat {
        UIFont.preferredFont(forTextStyle: uiKit, compatibleWith: UITraitCollection(preferredContentSizeCategory: .large))
            .pointSize
    }

    var uiKit: UIFont.TextStyle {
        switch self {
        case .largeTitle: .largeTitle
        case .title: .title1
        case .title2: .title2
        case .title3: .title3
        case .headline: .headline
        case .subheadline: .subheadline
        case .callout: .callout
        case .footnote: .footnote
        case .caption: .caption1
        case .caption2: .caption2
        default: .body
        }
    }
}
