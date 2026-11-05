import SwiftUI

/// How bright the sit screen's text is. It starts bright so it can be read while settling in,
/// then, unless dimming is off, fades to a resting level the user picks in Settings.
enum SitTextBrightness {
    /// `@AppStorage` key for fading the text after the first few seconds of a sit.
    static let dimKey = "dimSessionText"
    /// `@AppStorage` key for the resting opacity of the breath prompt once dimmed.
    static let levelKey = "sessionDimLevel"
    /// `@AppStorage` key for showing the "tap anywhere / two-finger tap to pause" hint during a sit.
    static let showHintKey = "showSessionHint"

    static let defaultLevel = 0.22
    static let levelRange = 0.08...0.6
    /// How long the text stays bright before fading.
    static let brightSeconds: Double = 5

    static let brightPrompt = 0.6
    static let brightHint = 0.45

    /// The hint sits a little behind the prompt so the breath stays the focus.
    static func hint(forPrompt prompt: Double) -> Double { prompt * 0.55 }
}

/// The text of the sit screen on its night background, shared by the sit itself and the preview in Settings.
struct SitScreenText: View {
    let prompt: String
    let showHint: Bool
    let promptOpacity: Double
    let hintOpacity: Double

    var body: some View {
        ZStack {
            Palette.night
            VStack {
                Spacer()
                Text(prompt)
                    .font(.title2.weight(.light))
                    .foregroundStyle(.white.opacity(promptOpacity))
                Spacer()
                if showHint {
                    Text("Tap anywhere when you notice you've drifted\nTwo-finger tap to pause")
                        .font(.footnote)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.white.opacity(hintOpacity))
                        .padding(.bottom, 24)
                }
            }
        }
    }
}
