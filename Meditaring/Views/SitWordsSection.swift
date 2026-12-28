import SwiftUI

/// The meditator's own words for the sit screen, in Natural breath's and Open awareness's settings.
struct SitWordsSection: View {
    let mode: SessionMode
    /// The app's own words, shown while the field is empty.
    let standard: String
    @AppStorage private var words: String

    init(mode: SessionMode, standard: String) {
        self.mode = mode
        self.standard = standard
        _words = AppStorage(wrappedValue: "", SitWords.storageKey(mode))
    }

    var body: some View {
        Section {
            TextField("Your words", text: Binding { words } set: {
                words = String($0.prefix(SitWords.limit))
            }, prompt: Text(verbatim: standard))
            .submitLabel(.done)
            .textInputAutocapitalization(.never)
            .accessibilityLabel("Your words")
            .changedMark(!Why.clean(words).isEmpty)
        } header: {
            Text("Sit screen")
        } footer: {
            Text(footer)
        }
    }

    private var footer: String {
        let text = String(localized: "Write what you'd like to read during the sit, once you've settled in. Leave it empty for the app's words.", comment: "Practice settings, Natural breath and Open awareness, Sit screen: the footer, under the field for the meditator's own words")
        guard mode.countsBreaths else { return text }
        return text + " " + String(localized: "While breaths are counted, the count shows instead.", comment: "Natural breath settings, Sit screen: the footer's last sentence; the count shows in place of the meditator's own words")
    }
}
