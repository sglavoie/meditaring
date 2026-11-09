import SwiftUI

/// The support page and privacy policy, which App Review asks to be reachable from inside the app.
struct AboutView: View {
    var body: some View {
        PaletteForm {
            Section {
                Link(destination: SiteLinks.support) {
                    Label("Support", systemImage: "questionmark.circle")
                }
                Link(destination: SiteLinks.privacy) {
                    Label("Privacy Policy", systemImage: "hand.raised")
                }
            } footer: {
                Text("Meditaring \(SiteLinks.version). Questions and bug reports are welcome on the support page.")
            }
        }
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack { AboutView() }
}
