import SwiftUI

struct GuideView: View {
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("The breath") {
                    Label("Breathe in through the nose (rising tone).", systemImage: "arrow.up")
                    Label("Take a second, shorter sip of air to fill up (brief high tone).", systemImage: "plus")
                    Label("Breathe out slowly through the mouth, longer than the inhale (falling tone).", systemImage: "arrow.down")
                }
                Section("The practice") {
                    Text("Your mind will wander. That's expected. When you notice, tap anywhere on the screen and return to the breath. You'll hear a soft chime.")
                    Text("Noticing is the skill being trained, so every return is a success, not a mistake.")
                }
                Section("Eyes-free") {
                    Text("The screen stays awake during a sit. If the phone locks anyway, the session keeps going: press your AirPods stem or the Lock Screen play/pause button to mark a return.")
                    Text("Hold anywhere on the screen to end early.")
                }
                Section("Your tree") {
                    Text("Each sit adds a ring. Longer sits make wider rings, and each return leaves a small mark. Days away leave a thin line. The tree never loses anything.")
                }
            }
            .navigationTitle("How it works")
            .toolbar { Button("Done") { dismiss() } }
        }
    }
}
