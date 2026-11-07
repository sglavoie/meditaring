import Foundation

/// Meditaring's website (website/ in this repository), linked from Settings.
enum SiteLinks {
    static let home = URL(string: "https://meditaring.sglavoie.com/")!
    static let support = URL(string: "https://meditaring.sglavoie.com/support/")!
    static let privacy = URL(string: "https://meditaring.sglavoie.com/privacy/")!

    /// The version and build, as the support page asks people to quote them ("0.1.0 (1)").
    static var version: String {
        let info = Bundle.main.infoDictionary
        let short = info?["CFBundleShortVersionString"] as? String ?? "?"
        let build = info?["CFBundleVersion"] as? String ?? "?"
        return "\(short) (\(build))"
    }
}
