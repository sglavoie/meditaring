import SwiftUI

/// The sit lengths as a row of numbers, the chosen one held in a pill of the practice's wood that
/// slides from one to the next. The fifth is the practice's own length; the sixth, where the
/// practice offers it, is no length at all.
struct LengthPicker: View {
    @Binding var slot: Int
    let lengths: SitLengths
    let custom: Int
    var offersOpen = false
    @Namespace private var namespace

    private var options: [Int] {
        Array(0...SitLengths.count) + (offersOpen ? [LengthChoice.openSlot] : [])
    }

    var body: some View {
        // At large text sizes the row no longer fits across the screen; the lengths then fold into
        // one capsule that opens them as a menu, rather than squeezing or cutting their numbers.
        ViewThatFits(in: .horizontal) {
            row
            menu
        }
    }

    private func minutes(_ option: Int) -> Int {
        option < SitLengths.count ? lengths[option] : SitLengths.clamped(custom)
    }

    private func spokenOption(_ option: Int) -> String {
        option < SitLengths.count ? Self.spoken(minutes(option))
            : option == SitLengths.count
                ? String(localized: "Your own length, \(Self.spoken(minutes(option)))", comment: "VoiceOver, a practice's length picker: the meditator's own length, e.g. 'Your own length, 25 minutes'")
            : String(localized: "Open-ended, no bell", comment: "VoiceOver, a practice's length picker: a sit with no set length")
    }

    /// "10 min", "Own · 25 min", "Open".
    private func written(_ option: Int) -> String {
        guard option != LengthChoice.openSlot else { return String(localized: "Open, no bell", comment: "A practice's length picker: a sit with no set length") }
        let parts = Self.parts(minutes(option))
        let length = String(localized: "\(parts.number) \(parts.unit)", comment: "A practice's length picker: a length, its number then its unit, '25 min', '1:30 h'")
        return option == SitLengths.count ? String(localized: "Your own · \(length)", comment: "A practice's length picker: the meditator's own length, e.g. 'Your own · 25 min'") : length
    }

    /// The lengths folded into one capsule of the practice's wood, naming the one chosen.
    private var menu: some View {
        Menu {
            Picker("Length", selection: Binding { slot } set: { new in withAnimation(Motion.place) { slot = new } }) {
                ForEach(options, id: \.self) { Text(written($0)).tag($0) }
            }
        } label: {
            HStack(spacing: 8) {
                Text(written(slot))
                    .font(.serif(.title3, weight: .semibold))
                    .monospacedDigit()
                Image(systemName: "chevron.up.chevron.down")
                    .font(.sans(.footnote, weight: .semibold))
            }
            .font(.sans(.title3, weight: .semibold))
            .foregroundStyle(Palette.onAccent)
            .padding(.horizontal, 20)
            .frame(maxWidth: .infinity, minHeight: 50)
            .background(Capsule().fill(Palette.accent))
            .contentShape(Capsule())
        }
        .accessibilityLabel("Length")
        .accessibilityValue(spokenOption(slot))
    }

    private var row: some View {
        HStack(spacing: 0) {
            ForEach(options, id: \.self) { option in
                let selected = option == slot
                let parts = option == LengthChoice.openSlot
                    ? (number: "∞", unit: String(localized: "open", comment: "A sit with no bell, as its length: under ∞ in a practice's length picker (shown in capitals), and beside the practice on the tree of all practice ('Box breathing · open')"))
                    : Self.parts(minutes(option))
                Button {
                    withAnimation(Motion.place) { slot = option }
                } label: {
                    VStack(spacing: 0) {
                        Text(parts.number)
                            .font(.serif(.title3, weight: selected ? .semibold : .regular))
                            .monospacedDigit()
                        Text(option == SitLengths.count
                             ? String(localized: "own", comment: "A practice's length picker: under the number, the meditator's own length; shown in capitals")
                             : parts.unit)
                            .font(.sans(.caption2, weight: .medium))
                            .textCase(.uppercase)
                            .tracking(0.6)
                            .lineLimit(1)
                            // A longer word, once translated, shrinks to fit its slot rather than being cut.
                            .minimumScaleFactor(0.6)
                            .opacity(0.75)
                    }
                    // Room either side, so the row folds into the menu before its numbers crowd.
                    .padding(.horizontal, 6)
                    .foregroundStyle(selected ? Palette.onAccent : Color.primary.opacity(0.72))
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .background {
                        if selected {
                            Capsule()
                                .fill(Palette.accent)
                                .shadow(color: Wood.bark.opacity(0.25), radius: 4, y: 2)
                                .matchedGeometryEffect(id: "chosen", in: namespace)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(spokenOption(option))
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(4)
        .background(Capsule().fill(Color(.secondarySystemFill)))
    }

    /// "10" over "min", "2" over "h", "1:30" over "h".
    nonisolated static func parts(_ minutes: Int) -> (number: String, unit: String) {
        let (h, m) = minutes.quotientAndRemainder(dividingBy: 60)
        if h == 0 { return ("\(m)", String(localized: "min", comment: "The unit after a number of minutes, '30 min': a length's picker and the custom length's dial")) }
        let hours = String(localized: "h", comment: "The unit after a number of hours, '2 h': a length's picker and the custom length's dial")
        return m == 0 ? ("\(h)", hours) : ("\(h):\(String(format: "%02d", m))", hours)
    }

    private static func spoken(_ minutes: Int) -> String {
        Duration.seconds(minutes * 60).formatted(.units(allowed: [.hours, .minutes], width: .wide))
    }
}

/// The pages as tiny trunks, each in its practice's own outline: the one on screen in its wood,
/// the others pale. Tapping one goes to it.
struct TrunkDots: View {
    let pages: [TreeScope]
    @Binding var selection: TreeScope

    var body: some View {
        HStack(spacing: 10) {
            ForEach(pages) { page in
                let selected = page == selection
                Button {
                    withAnimation(Motion.change) { selection = page }
                } label: {
                    TrunkGlyph(shape: .of(page.mode), wood: page.mode.map { Wood.swatch(for: $0) } ?? Wood.swatch(for: nil),
                               selected: selected)
                        .frame(width: selected ? 15 : 9, height: selected ? 15 : 9)
                        .frame(width: 18, height: 22)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(page.title)
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 2)
        .background(Capsule().fill(Color(.secondarySystemFill)))
        .animation(Motion.place, value: selection)
        .sensoryFeedback(.selection, trigger: selection)
    }
}

/// The Mac's way between trees, where a mouse can't swipe: an arrow at each side of the page, each
/// naming the tree it goes to, gone at the first and last.
struct PageArrows: View {
    let pages: [TreeScope]
    @Binding var selection: TreeScope

    var body: some View {
        let index = pages.firstIndex(of: selection) ?? 0
        HStack {
            arrow("chevron.left", to: index > 0 ? pages[index - 1] : nil)
            Spacer()
            arrow("chevron.right", to: index + 1 < pages.count ? pages[index + 1] : nil)
        }
        .padding(.horizontal, 16)
        .animation(Motion.place, value: selection)
    }

    @ViewBuilder
    private func arrow(_ symbol: String, to page: TreeScope?) -> some View {
        if let page {
            Button {
                withAnimation(Motion.change) { selection = page }
            } label: {
                Image(systemName: symbol)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Palette.surface))
                    .shadow(color: .black.opacity(0.08), radius: 4, y: 1)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .help(page.title)
            .accessibilityLabel(page.title)
            .transition(.opacity)
        } else {
            Color.clear.frame(width: 44, height: 44)
        }
    }
}

/// One trunk's outline, its lobes exaggerated so the shape still shows at the size of a dot.
struct TrunkGlyph: View {
    let shape: TrunkShape
    let wood: Color
    let selected: Bool

    var body: some View {
        Canvas { context, size in
            let bold = TrunkShape(lobes: shape.lobes.map { .init(count: $0.count, amplitude: $0.amplitude * 3.5, phase: $0.phase) })
            let wobble = Wobble(shape: bold)
            let radius = min(size.width, size.height) / 2 / (1 + wobble.maxShape)
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let outline = wobble.path(center: center, radius: radius - 0.6, seed: 0)
            if selected {
                context.fill(outline, with: .color(wood))
                context.stroke(wobble.path(center: center, radius: radius * 0.45, seed: 0),
                               with: .color(Wood.latewood.opacity(0.8)), lineWidth: 0.7)
                context.stroke(outline, with: .color(Wood.bark), lineWidth: 1.2)
            } else {
                context.fill(outline, with: .color(.secondary.opacity(0.45)))
            }
        }
    }
}

/// A practice's sign wherever it's named: its trunk's outline in its own wood, as the page dots
/// draw it. Nil is the tree of all practice. The app's own mark rather than a stock symbol, so a
/// practice looks the same on its page, in a menu, in the stats and on the plan.
struct PracticeMark: View {
    let mode: SessionMode?

    var body: some View {
        TrunkGlyph(shape: .of(mode), wood: Wood.swatch(for: mode), selected: true)
            .accessibilityHidden(true)
    }

    /// The mark as an image, for menus and pickers, which only take images as icons. Drawn once
    /// per practice, size and scale, and kept in its own colours rather than tinted.
    @MainActor
    static func image(_ mode: SessionMode?, side: Double = 20) -> Image {
        let scale = UIScreen.main.scale
        let key = "\(mode?.rawValue ?? "all")-\(side)-\(scale)"
        if let cached = cache[key] { return Image(uiImage: cached) }
        let renderer = ImageRenderer(content: PracticeMark(mode: mode).frame(width: side, height: side))
        renderer.scale = scale
        guard let drawn = renderer.uiImage?.withRenderingMode(.alwaysOriginal) else { return Image(systemName: "circle") }
        cache[key] = drawn
        return Image(uiImage: drawn)
    }

    @MainActor private static var cache: [String: UIImage] = [:]
}

extension Label where Title == Text, Icon == PracticeMarkIcon {
    /// A practice's name beside its mark.
    init(practice mode: SessionMode?, title: String? = nil) {
        self.init { Text(title ?? mode?.title ?? String(localized: "All practice", comment: "The tree of every practice together, as a title or a choice")) } icon: { PracticeMarkIcon(mode: mode) }
    }
}

/// The mark at the size of the text beside it, as a symbol would be.
struct PracticeMarkIcon: View {
    let mode: SessionMode?
    @ScaledMetric(relativeTo: .body) private var side = 18.0

    var body: some View {
        PracticeMark(mode: mode).frame(width: side, height: side)
    }
}

/// The app's two buttons, in the same hand as the length pill and the slide to begin: a capsule of
/// moss with its label in the serif for the way on, and a quiet linen one for everything else.
/// Moss is what can be pressed; gold is kept for the sit happening now.
struct WoodButtonStyle: ButtonStyle {
    enum Kind { case primary, quiet }
    enum Size { case large, small }
    var kind = Kind.primary
    var size = Size.large
    @Environment(\.isEnabled) private var isEnabled
    /// The small button's room either side of its label.
    static let smallInset = 18.0

    func makeBody(configuration: Configuration) -> some View {
        let primary = kind == .primary
        configuration.label
            .font(size == .large ? .serif(.body, weight: primary ? .semibold : .medium) : .serif(.callout, weight: .medium))
            .foregroundStyle(primary ? Palette.onAccent : Color.primary)
            .padding(.horizontal, size == .large ? 22 : Self.smallInset)
            .padding(.vertical, size == .large ? 0 : 10)
            .frame(minHeight: size == .large ? 50 : 36)
            // Its label's full height even where the page is short of room: a frame with only a
            // least height would take the height offered and let a wrapped label spill past the capsule.
            .fixedSize(horizontal: false, vertical: true)
            .background {
                if primary {
                    Capsule()
                        .fill(Palette.accent)
                        .shadow(color: Wood.bark.opacity(0.25), radius: 4, y: 2)
                } else {
                    Pill().fill(Color(.secondarySystemFill))
                }
            }
            .contentShape(Pill())
            .opacity(isEnabled ? (configuration.isPressed ? 0.78 : 1) : 0.4)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(Motion.respond, value: configuration.isPressed)
    }
}

/// A capsule while its label keeps to one line; a label that wraps keeps the same round corners and
/// gets straight sides, rather than a half circle at each end crowding its lines.
private struct Pill: Shape {
    func path(in rect: CGRect) -> Path {
        Path(roundedRect: rect, cornerRadius: min(rect.height / 2, 21), style: .continuous)
    }
}

extension ButtonStyle where Self == WoodButtonStyle {
    /// The way on: Done, Resume, Begin day.
    static var wood: WoodButtonStyle { WoodButtonStyle() }
    /// Everything else: End sit, Skip, Keep a print.
    static var woodQuiet: WoodButtonStyle { WoodButtonStyle(kind: .quiet) }
    /// A small quiet capsule, for a line that opens something.
    static var woodQuietSmall: WoodButtonStyle { WoodButtonStyle(kind: .quiet, size: .small) }
}
