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
    /// `@AppStorage` key for whether the hint has been put away on its own, once, so turning it
    /// back on afterwards keeps it on.
    static let hintRetiredKey = "sessionHintRetired"
    /// How many sits kept before the hint goes on its own: the gestures are known by then.
    static let hintRetiresAfter = 10

    /// Whether to put the hint away now: once, when enough sits have been kept.
    static func retiresHint(sitsKept: Int, retired: Bool) -> Bool {
        !retired && sitsKept >= hintRetiresAfter
    }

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
                    // The app speaking, so in the serif, as on every page it speaks from.
                    .font(.serif(.title2, weight: .light))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white.opacity(promptOpacity))
                    .padding(.horizontal, 24)
                Spacer()
                if showHint {
                    hint
                        .font(.sans(.footnote))
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.white.opacity(hintOpacity))
                        .padding(.bottom, 24)
                }
            }
        }
    }

    /// How a return is made, taken back, and how to pause: by touch, or on a Mac by click and keyboard.
    private var hint: Text {
        Hardware.isMac
            ? Text("Click or press Space when you notice you've drifted\nDouble-click or press ⌘Z to undo\nPress Esc to pause", comment: "The sit screen's hint on a Mac, three lines: a click or the space bar marks a return, a double click or Command-Z takes the last one back, the Escape key pauses")
            : Text("Tap anywhere when you notice you've drifted\nDouble-tap to undo\nTwo-finger tap to pause", comment: "The sit screen's hint, three lines: a tap marks a return, a double tap takes the last one back, a two-finger tap pauses")
    }
}

/// A warm glow that swells with each inhale and ebbs with each exhale. In a dim room it can be
/// seen through closed eyelids, so the breath can be followed without a sound or a look. On unless
/// turned off, held still between breaths, and gone when the breath is unpaced.
enum BreathLight {
    /// `@AppStorage` key for the glow.
    static let key = "breathLight"
    /// On from the start: the one light a sit shows, and the first thing an open eye sees of the breath.
    static let defaultOn = true
    /// How bright the glow gets at the top of a breath.
    static let peak = 0.5
    /// The gold of now, the one warm light a sit shows.
    static let color = Palette.now

    /// How full the light is, 0...1, at a moment of the breath. A cyclic sigh's first inhale
    /// fills most of it and the top-up the rest.
    static func level(_ moment: BreathMoment, topsUp: Bool) -> Double {
        let p = moment.progress * moment.progress * (3 - 2 * moment.progress)
        switch moment.phase {
        case .inhale: return (topsUp ? 0.8 : 1) * p
        case .topUp: return 0.8 + 0.2 * p
        case .holdIn: return 1
        case .exhale: return 1 - p
        case .holdOut, .settling, .open, .focus, .closing, .overtime, .finished: return 0
        }
    }
}

/// The breath light itself: a wide soft disc of warm light rising from the middle of the screen.
struct BreathGlow: View {
    let level: Double

    var body: some View {
        GeometryReader { proxy in
            let side = max(proxy.size.width, proxy.size.height)
            RadialGradient(colors: [BreathLight.color, BreathLight.color.opacity(0.35), .clear],
                           center: .center, startRadius: 0, endRadius: side * (0.32 + 0.18 * level))
                .opacity(BreathLight.peak * level)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The breath light as Settings previews it: a slow, even breath in and out on a loop, so the
/// glow can be seen before a sit. Held part full when motion is reduced.
struct BreathGlowPreview: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Seconds for each of the breath in and the breath out.
    private static let half = 4.0

    var body: some View {
        if reduceMotion {
            BreathGlow(level: 0.7)
        } else {
            TimelineView(.animation) { context in
                BreathGlow(level: Self.level(at: context.date))
            }
        }
    }

    private static func level(at date: Date) -> Double {
        let t = date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: half * 2)
        let moment = t < half
            ? BreathMoment(phase: .inhale, cycleIndex: 0, progress: t / half)
            : BreathMoment(phase: .exhale, cycleIndex: 0, progress: (t - half) / half)
        return BreathLight.level(moment, topsUp: false)
    }
}
