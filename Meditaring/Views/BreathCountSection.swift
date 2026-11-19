import SwiftUI

/// Natural breath's count to ten, in its settings: on or off, how long each breath lasts, and
/// what marks each count: bells, taps or both. One of the two always stays on. The previews play through the settings page's own player
/// and taps, so they stop with everything else when it closes.
struct BreathCountSection: View {
    let preview: SoundPreview
    let taps: SessionHaptics
    @AppStorage(BreathCounting.storageKey) private var counting = BreathCounting()
    @State private var pace = CountPacePreview()

    var body: some View {
        Section {
            Toggle(isOn: $counting.isOn.animation(Motion.change)) {
                Label("Count breaths", systemImage: "number")
            }
            .changedMark(counting.isOn)
            .accessibilityHint("Count each breath from one to ten, then start again at one.")
            if counting.isOn {
                Stepper(value: $counting.seconds, in: BreathCounting.secondsRange) {
                    LabeledContent {
                        Text("\(counting.seconds) s").monospacedDigit()
                    } label: {
                        Label("Seconds a count lasts", systemImage: "metronome")
                    }
                }
                .changedMark(counting.seconds != BreathCounting().seconds)
                // With no haptics, the bells are all there is to mark the count, so there's no choice.
                if Hardware.hasHaptics {
                    Toggle(isOn: $counting.bells) {
                        Label("A bell at each count", systemImage: "bell")
                    }
                    // The last of the two left on can't be turned off: something has to mark the count.
                    .disabled(!counting.taps)
                    .changedMark(!counting.bells)
                    .accessibilityHint("A soft bell rings with each breath, rising in pitch from one to ten.")
                    Toggle(isOn: $counting.taps) {
                        Label("A tap at each count", systemImage: "hand.tap")
                    }
                    .disabled(!counting.bells)
                    .changedMark(!counting.taps)
                    .accessibilityHint("A firm tap at one and a soft tap at every other count, so you can follow the count by touch.")
                }
                tryPace
            }
        } header: {
            Text("Counting")
        } footer: {
            Text(footer)
        }
    }

    /// Counts at the chosen pace, as a sit would, until stopped, so the pace can be set by breathing
    /// along: a change to Seconds a count lasts takes hold at once.
    private var tryPace: some View {
        Button {
            if pace.isRunning {
                pace.stop()
            } else {
                // Read from the defaults each time, not through this view's `@AppStorage`: a copy
                // captured here keeps the value it had at the start, so changes wouldn't reach it.
                pace.start(preview: preview, taps: taps) { BreathCounting.saved() }
            }
        } label: {
            LabeledContent {
                if pace.isRunning {
                    Text(pace.count, format: .number)
                        .font(.serif(.title3))
                        .monospacedDigit()
                        .foregroundStyle(.primary)
                        .contentTransition(.numericText())
                        .animation(Motion.change, value: pace.count)
                }
            } label: {
                Label(pace.isRunning ? String(localized: "Stop", comment: "Natural breath settings, Counting: stops the count playing at the chosen pace")
                                     : String(localized: "Try this pace", comment: "Natural breath settings, Counting: plays the count at the chosen pace, as a sit would, until stopped"),
                      systemImage: pace.isRunning ? "stop.fill" : "play.fill")
            }
        }
        .accessibilityValue(pace.isRunning ? Text(pace.count, format: .number) : Text(""))
        .accessibilityHint("Plays the count at this pace, as a sit would, until you stop it. Breathe along and change Seconds a count lasts until it matches you.")
        .onDisappear { pace.stop() }
    }

    private var footer: String {
        guard counting.isOn else {
            return String(localized: "Count each breath from one to ten, then start again at one. Losing count is drifting: notice it, tap, and begin again at one.", comment: "Natural breath settings, Counting: the footer, with counting off")
        }
        let perMinute = counting.perMinute.formatted(.number.precision(.fractionLength(0...1)))
        var text = String(localized: "The count moves on every \(counting.seconds) seconds, about \(perMinute) breaths a minute. Set it close to your own breath, then let the breath be.", comment: "Natural breath settings, Counting: the footer, with counting on; the seconds each count lasts, then how many counts a minute")
        if counting.bells || !Hardware.hasHaptics {
            text += " " + String(localized: "A soft bell rings at each count, from low at one to high at ten, so you know where you are with your eyes closed.", comment: "Natural breath settings, Counting: the footer, with counting and its bells on; follows the footer's first sentences")
        }
        if Hardware.hasHaptics {
            text += " " + (counting.taps
                ? String(localized: "A firm tap marks each count of one and a soft tap every other count, even when sits play sound only.", comment: "Natural breath settings, Counting: the footer, with counting and its taps on; follows the footer's first sentences")
                : String(localized: "With the phone face down, or with Haptics only on, taps stand in for the bells.", comment: "Natural breath settings, Counting: the footer, with counting on, its bells on and its taps off; follows the footer's first sentences"))
        }
        text += " " + String(localized: "Try this pace to breathe along, and change Seconds a count lasts until it feels like your own.", comment: "Natural breath settings, Counting: the footer's last sentence, with counting on; 'Try this pace' and 'Seconds a count lasts' name the controls above")
        return text
    }
}

/// The count played at the meditator's pace in settings, one count after another until stopped,
/// as a sit plays it: each count's bell, and the hard tap at one and soft taps at the rest, as
/// each is set. The pace, bells and taps are read again on every step, so changing them while it
/// plays takes hold at once.
@MainActor
@Observable
final class CountPacePreview {
    private(set) var isRunning = false
    /// The count sounding now, 1 to `BreathCounting.length`.
    private(set) var count = 1
    @ObservationIgnored private var task: Task<Void, Never>?

    func start(preview: SoundPreview, taps: SessionHaptics, counting: @escaping @MainActor () -> BreathCounting) {
        stop()
        isRunning = true
        task = Task { [weak self] in
            var index = 0
            var previous: (number: Int, pace: Double, since: Double)?
            while !Task.isCancelled {
                let number = SessionPlan.countNumber(index)
                let struck = ContinuousClock.now
                let setting = counting()
                if setting.bells {
                    let pace = Double(setting.seconds)
                    let tail = previous
                    preview.playOnce { rate in CountBell.strike(number: number, pace: pace, previous: tail, sampleRate: rate) }
                }
                if setting.taps { if number == 1 { taps.feelCountOne() } else { taps.feelCount() } }
                self?.count = number
                // Checked often rather than slept through, so a new pace takes hold mid-count, and
                // a bell still ringing stops as soon as the bells are turned off.
                var ringing = setting.bells
                while !Task.isCancelled {
                    let now = counting()
                    if ringing && !now.bells {
                        preview.stopAll()
                        ringing = false
                    }
                    guard ContinuousClock.now - struck < .seconds(now.seconds) else { break }
                    try? await Task.sleep(for: .milliseconds(50))
                }
                let elapsed = (ContinuousClock.now - struck) / .seconds(1)
                previous = ringing ? (number, Double(setting.seconds), elapsed) : nil
                index += 1
            }
        }
    }

    func stop() {
        task?.cancel()
        task = nil
        isRunning = false
        count = 1
    }
}
