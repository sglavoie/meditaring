import SwiftUI

/// Explains one mode when given one, followed by what every mode shares.
/// Without a mode it explains the global tree and the shared practice.
struct GuideView: View {
    var mode: SessionMode?
    @Environment(\.dismiss) private var dismiss
    @AppStorage(BoxTiming.storageKey) private var boxTiming = BoxTiming()

    var body: some View {
        NavigationStack {
            List {
                switch mode {
                case .natural:
                    Section("The breath") {
                        Text("Don't control the breath. Let it be fast or slow, deep or shallow, and simply feel it: the air at the nostrils, or the rise and fall of the belly.")
                        Text("There are no cues to follow. A quiet drone plays and a bell rings when the time is up.")
                    }
                case .cyclicSigh:
                    Section("The breath") {
                        Label("Breathe in through the nose (rising tone).", systemImage: "arrow.up")
                        Label("Take a second, shorter sip of air to fill up (brief high tone).", systemImage: "plus")
                        Label("Breathe out slowly through the mouth, longer than the inhale (falling tone).", systemImage: "arrow.down")
                    }
                    Section("Pacing") {
                        Text("Each breath takes 10 seconds: 3 in, 1 more in, 6 out. A sit rounds up to a whole breath, so it never ends partway through an exhale.")
                    }
                case .box:
                    Section("The breath") {
                        Label("Breathe in through the nose (rising tone).", systemImage: "arrow.up")
                        Label("Hold with full lungs, relaxed, not straining (soft high hum).", systemImage: "pause")
                        Label("Breathe out slowly (falling tone).", systemImage: "arrow.down")
                        Label("Rest with empty lungs (soft low hum).", systemImage: "pause")
                    }
                    Section("Timing") {
                        Text("Your box is \(boxTiming.inhale) s in, \(boxTiming.holdIn) s hold, \(boxTiming.exhale) s out, \(boxTiming.holdOut) s hold. Change it with the timing button above Begin. A hold set to 0 is skipped.")
                        Text("If a hold feels like a struggle, shorten it. The breath should stay easy.")
                    }
                case nil:
                    Section("Your trees") {
                        Text("Every practice grows its own tree, and every sit also grows this one, which holds them all. Swipe to see each practice and begin a sit from it.")
                    }
                }
                Section("The practice") {
                    Text("Your mind will wander. That's expected. When you notice, tap anywhere on the screen and return to the breath. You'll hear a soft chime, or feel a tap if the sit is silent.")
                    Text("Noticing is the skill being trained, so every return is a success, not a mistake.")
                }
                Section("Eyes-free") {
                    Text("The screen stays awake during a sit. If the phone locks anyway, the session keeps going: press your AirPods stem or the Lock Screen play/pause button to mark a return.")
                    Text("Tap with two fingers to pause, for an interruption. The sit stops where it is; resume when you're ready, or end it there. A call, Siri or disconnected headphones pause it too, and each pause is kept with the sit.")
                }
                Section("Rings") {
                    Text("Each recent sit adds a ring to the pale outer wood. Longer sits make wider rings, and each return leaves a small mark.")
                    Text("After four weeks, sits settle into the darker heartwood at the centre: a ring for each month of this year and last, and a ring for each year before. Their returns show as speckles. Old practice is gathered up, never lost.")
                    Text("Each practice is its own wood, so the tree of all practice shows which one grew each ring. A month of mixed practice is split into a slice per practice. Breaks leave a thin dark line there; a practice's own tree skips them, since nobody does every practice every day.")
                    Text("Tap a practice under the tree of all practice, or a timing under a practice's own tree, to bring those rings forward and see their totals. Tap it again to see every ring.")
                }
            }
            .navigationTitle(mode?.title ?? "How it works")
            .toolbar { Button("Done") { dismiss() } }
        }
    }
}
