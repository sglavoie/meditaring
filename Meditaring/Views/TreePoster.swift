import CoreTransferable
import SwiftUI
import UniformTypeIdentifiers

/// A tree as a print: the slice on warm paper, its name, the time it spans and what it holds.
/// Always light, the way paper is, whatever the phone's appearance.
struct TreePoster: View {
    let title: String
    let data: TreeData
    let shape: TrunkShape

    static let size = CGSize(width: 1200, height: 1600)

    var body: some View {
        VStack(spacing: 0) {
            Text(title)
                .font(.system(size: 64, weight: .light, design: .serif))
                .padding(.top, 110)
            if let span {
                Text(span)
                    .font(.system(size: 26, weight: .regular, design: .serif))
                    .italic()
                    .foregroundStyle(.secondary)
                    .padding(.top, 14)
            }
            Spacer(minLength: 40)
            TreeRingView(rings: data.rings, shape: shape, lifelike: true)
                .frame(width: 900, height: 900)
            Spacer(minLength: 40)
            Text(totals)
                .font(.system(size: 26, design: .serif))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(8)
            Text("MEDITARING")
                .font(.system(size: 16, weight: .medium))
                .tracking(6)
                .foregroundStyle(.tertiary)
                .padding(.top, 50)
                .padding(.bottom, 80)
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .background(Palette.background)
        .environment(\.colorScheme, .light)
    }

    /// "March 2025 – November 2026", or a single month.
    private var span: String? {
        guard let first = data.sources.first?.date, let last = data.sources.last?.date else { return nil }
        let style = Date.FormatStyle.dateTime.month(.wide).year()
        let from = first.formatted(style), to = last.formatted(style)
        return from == to ? from : "\(from) – \(to)"
    }

    private var totals: String {
        let total = data.total
        guard total.sits > 0 else { return "A seedling, its first ring still to grow." }
        return "\(Format.count(total.sits, "sit")) · \(Format.count(total.returns, "return"))\n"
            + Format.practiceTime(minutes: total.minutes)
    }

    /// The poster as a PNG, twice its point size.
    @MainActor
    func png() -> Data? {
        let renderer = ImageRenderer(content: self)
        renderer.scale = 2
        return renderer.uiImage?.pngData()
    }
}

/// A tree's poster for the share sheet, drawn only once someone chooses where it goes.
struct TreePosterFile: Transferable {
    let title: String
    let data: TreeData
    let shape: TrunkShape

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { file in
            let png = await MainActor.run {
                TreePoster(title: file.title, data: file.data, shape: file.shape).png()
            }
            guard let png else { throw CocoaError(.fileWriteUnknown) }
            return png
        }
        .suggestedFileName { "\($0.title) tree.png" }
    }
}
