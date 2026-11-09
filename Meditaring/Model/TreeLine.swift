import Foundation

/// The tree's one voice: the line under it. Everything the home screen has to say goes here, one
/// thing at a time, so a busy day never stacks a greeting, a merge and a hint on top of each other.
/// What isn't said waits: a hint not yet told stays untold, and a month that settled into the
/// heartwood still settles, without words.
///
/// The order: a group the meditator tapped answers their own question first; then a welcome back,
/// which holds the line for the day; then a month settling into the heartwood; then a gesture of the
/// tree to tell of; and otherwise the totals.
enum TreeLine: Equatable {
    case highlight(String)
    case welcome(String)
    case settled(String)
    case hint(TreeHint)
    case totals(String)

    static func pick(highlight: String?, welcome: String?, settled: String?, hint: TreeHint?,
                     totals: String) -> TreeLine {
        if let highlight { return .highlight(highlight) }
        if let welcome { return .welcome(welcome) }
        if let settled { return .settled(settled) }
        if let hint { return .hint(hint) }
        return .totals(totals)
    }

    /// Whether a settled month or a hint can be said now: only when neither a highlight nor a welcome
    /// holds the line, so a hint isn't used up unseen.
    static func hasRoom(highlight: String?, welcome: String?) -> Bool {
        highlight == nil && welcome == nil
    }

    var text: String {
        switch self {
        case .highlight(let text), .welcome(let text), .settled(let text), .totals(let text): text
        case .hint(let hint): hint.line
        }
    }

    /// A greeting is said to the meditator, in the primary colour; the rest label the tree.
    var isGreeting: Bool {
        if case .welcome = self { true } else { false }
    }
}
