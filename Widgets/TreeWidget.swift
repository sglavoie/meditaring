import SwiftUI
import UIKit
import WidgetKit

/// Your tree on the Home Screen, in StandBy and on the Lock Screen: the picture the app drew of
/// it last, and a line on when you last sat. It invites a sit; it never counts the days missed.
struct TreeWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "tree", provider: TreeProvider()) { entry in
            TreeWidgetView(entry: entry)
                .containerBackground(for: .widget) { WidgetPaper() }
        }
        .configurationDisplayName("Your tree")
        .description("Every sit grows a ring.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular])
    }
}

struct TreeEntry: TimelineEntry {
    let date: Date
    let image: UIImage?
    let summary: TreeSummary?
    /// The tree as a slice of wood under a lamp, for StandBy.
    var lampImage: UIImage? = nil
}

struct TreeProvider: TimelineProvider {
    func placeholder(in context: Context) -> TreeEntry {
        TreeEntry(date: .now, image: nil, summary: nil)
    }

    func getSnapshot(in context: Context, completion: @escaping (TreeEntry) -> Void) {
        completion(entry())
    }

    /// The app reloads the widget whenever the tree changes; the next midnight changes "Sat today".
    func getTimeline(in context: Context, completion: @escaping (Timeline<TreeEntry>) -> Void) {
        let calendar = Calendar.current
        let midnight = calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: .now)) ?? .now
        completion(Timeline(entries: [entry()], policy: .after(midnight)))
    }

    private func entry() -> TreeEntry {
        let image = AppGroup.treeImageURL.flatMap { UIImage(contentsOfFile: $0.path(percentEncoded: false)) }
        let lamp = AppGroup.treeLampImageURL.flatMap { UIImage(contentsOfFile: $0.path(percentEncoded: false)) }
        return TreeEntry(date: .now, image: image, summary: TreeSummary.load(), lampImage: lamp)
    }
}

/// The app's warm paper by day and the mark's night after dark.
private struct WidgetPaper: View {
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        scheme == .dark ? MarkColor.night : MarkColor.paper
    }
}

struct TreeWidgetView: View {
    let entry: TreeEntry
    @Environment(\.widgetFamily) private var family
    /// Off in StandBy, where the widget sits on black with no background of its own.
    @Environment(\.showsWidgetContainerBackground) private var showsBackground
    @Environment(\.widgetRenderingMode) private var renderingMode

    private var hasRings: Bool { (entry.summary?.sits ?? 0) > 0 }

    var body: some View {
        switch family {
        case .accessoryCircular:
            tree.widgetAccentable()
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 2) {
                Text("Your tree").font(.headline).fontDesign(.serif)
                Text(hasRings ? entry.summary?.practiceTime ?? ""
                     : String(localized: "Your first ring will grow here.", comment: "Lock Screen widget, under 'Your tree': no sit kept yet"))
                    .font(.caption)
                if let line = entry.summary?.lastSatLine(now: entry.date) {
                    Text(line).font(.caption).foregroundStyle(.secondary)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .systemMedium:
            HStack(spacing: 16) {
                tree
                VStack(alignment: .leading, spacing: 6) {
                    Text("Your tree")
                        .font(.headline)
                        .fontDesign(.serif)
                    if hasRings, let summary = entry.summary {
                        Text(summary.practiceTime).font(.subheadline)
                        Text(summary.counts).font(.caption).foregroundStyle(.secondary)
                    } else {
                        Text("Your first ring will grow here.").font(.subheadline)
                    }
                    Spacer(minLength: 0)
                    if let line = entry.summary?.lastSatLine(now: entry.date) {
                        Text(line).font(.caption.weight(.medium)).foregroundStyle(Color(red: 0.62, green: 0.42, blue: 0.26))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        case .systemSmall where !showsBackground && renderingMode == .fullColor:
            standBy
        default:
            VStack(spacing: 6) {
                tree
                if let line = entry.summary?.lastSatLine(now: entry.date) {
                    Text(line)
                        .font(.caption2.weight(.medium))
                        .fontDesign(.serif)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    /// StandBy, on the bedside table: the slice under its lamp, dim and warm, on the dark of the
    /// room, and the line beneath it in lamplight rather than white.
    private var standBy: some View {
        VStack(spacing: 4) {
            if let lamp = entry.lampImage {
                Image(uiImage: lamp)
                    .resizable()
                    .scaledToFit()
                    .opacity(0.82)
                    .accessibilityLabel("Your tree")
            } else {
                tree
            }
            if let line = entry.summary?.lastSatLine(now: entry.date) {
                Text(line)
                    .font(.caption2)
                    .fontDesign(.serif)
                    .italic()
                    .foregroundStyle(Color(red: 0.95, green: 0.70, blue: 0.40).opacity(0.7))
            }
        }
    }

    @ViewBuilder
    private var tree: some View {
        if let image = entry.image {
            Image(uiImage: image)
                .resizable()
                .scaledToFit()
                .accessibilityLabel("Your tree")
        } else {
            Circle()
                .fill(Color(red: 0.87, green: 0.74, blue: 0.56))
                .overlay(Circle().strokeBorder(Color(red: 0.30, green: 0.20, blue: 0.13), lineWidth: 2))
                .padding(8)
                .accessibilityLabel("A seedling")
        }
    }
}
