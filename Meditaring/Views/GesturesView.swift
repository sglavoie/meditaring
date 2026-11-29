import SwiftUI

/// One gesture, or key, and what it does: "Two-finger tap", "Pause".
struct SitGesture: Identifiable {
    let how: String
    let does: String
    var id: String { how }
}

/// Every gesture the app answers, in one place, for the guide and Settings: during a sit, after it,
/// and from a keyboard. Each device gets its own: a Mac is clicked, not tapped, and only an iPhone
/// can be laid face down, picked up or shaken.
enum SitGestures {
    /// The gestures of a sit, from the first tap to the bell.
    @MainActor static var duringSit: [SitGesture] {
        if Hardware.isMac {
            return [
                SitGesture(how: String(localized: "Click, or press Space", comment: "Gestures, on a Mac: how to mark a return"),
                           does: String(localized: "Mark a return", comment: "Gestures: what a tap or click does during a sit")),
                SitGesture(how: String(localized: "Double-click, or press Command-Z", comment: "Gestures, on a Mac: how to undo the last return"),
                           does: String(localized: "Undo the last return", comment: "Gestures: what a double tap or double click does during a sit")),
                SitGesture(how: String(localized: "Right-click, or press Esc", comment: "Gestures, on a Mac: how to pause"),
                           does: String(localized: "Pause", comment: "Gestures: what a two-finger tap or right click does during a sit")),
                SitGesture(how: String(localized: "Press Command-Delete", comment: "Gestures, on a Mac: how to discard the sit"),
                           does: String(localized: "Discard the sit, after asking", comment: "Gestures: what Command-Delete does during a sit: it pauses and asks before discarding")),
                SitGesture(how: String(localized: "Headphones' play/pause", comment: "Gestures, on a Mac: pressing an AirPods stem or a headset's play/pause button"),
                           does: String(localized: "Mark a return, or resume when paused", comment: "Gestures: what a headset or Lock Screen press does during a sit")),
            ]
        }
        var all = [
            SitGesture(how: String(localized: "Tap anywhere", comment: "Gestures: how to mark a return"),
                       does: String(localized: "Mark a return", comment: "Gestures: what a tap or click does during a sit")),
            SitGesture(how: String(localized: "Double-tap", comment: "Gestures: how to undo the last return"),
                       does: String(localized: "Undo the last return", comment: "Gestures: what a double tap or double click does during a sit")),
            SitGesture(how: String(localized: "Two-finger tap", comment: "Gestures: how to pause"),
                       does: String(localized: "Pause, then resume, end or discard the sit", comment: "Gestures: what a two-finger tap does during a sit: it pauses, and the paused screen offers Resume, End sit and Discard sit")),
            SitGesture(how: String(localized: "AirPods stem, or Lock Screen play/pause", comment: "Gestures: pressing an AirPods stem or the Lock Screen's play/pause button"),
                       does: String(localized: "Mark a return, or resume when paused", comment: "Gestures: what a headset or Lock Screen press does during a sit")),
        ]
        if Hardware.hasHaptics {
            all.append(SitGesture(how: String(localized: "Lay the phone face down", comment: "Gestures, on an iPhone: laying it face down during a sit"),
                                  does: String(localized: "Taps stop counting, so the glass can rest on a cushion", comment: "Gestures, on an iPhone: what laying it face down does to taps during a sit")))
        }
        return all
    }

    /// After the bell and after the summary.
    @MainActor static var afterSit: [SitGesture] {
        if Hardware.isMac {
            return [SitGesture(how: String(localized: "Click, or press Space", comment: "Gestures, on a Mac: how to mark a return"),
                               does: String(localized: "See your ring, after the bell", comment: "Gestures: what a tap or click does on the dark screen after the bell"))]
        }
        var all = [SitGesture]()
        if Hardware.hasHaptics {
            all.append(SitGesture(how: String(localized: "Pick up the phone, or tap", comment: "Gestures, on an iPhone: what brings up the summary after the bell"),
                                  does: String(localized: "See your ring, after the bell", comment: "Gestures: what a tap or click does on the dark screen after the bell")))
            all.append(SitGesture(how: String(localized: "Shake the phone", comment: "Gestures, on an iPhone: shaking it, as in Notes"),
                                  does: String(localized: "Undo the last sit kept, or redo it", comment: "Gestures, on an iPhone: what shaking does after a sit")))
        } else {
            all.append(SitGesture(how: String(localized: "Tap", comment: "Gestures, on an iPad: what brings up the summary after the bell"),
                                  does: String(localized: "See your ring, after the bell", comment: "Gestures: what a tap or click does on the dark screen after the bell")))
        }
        return all
    }

    /// An iPad's keyboard does what a Mac's does; a Mac's keys are already in its gestures.
    @MainActor static var keyboard: [SitGesture] {
        guard Hardware.isPad else { return [] }
        return [
            SitGesture(how: String(localized: "Space", comment: "Gestures, an iPad's keyboard: the space bar"),
                       does: String(localized: "Mark a return", comment: "Gestures: what a tap or click does during a sit")),
            SitGesture(how: String(localized: "Command-Z", comment: "Gestures, an iPad's keyboard"),
                       does: String(localized: "Undo the last return", comment: "Gestures: what a double tap or double click does during a sit")),
            SitGesture(how: String(localized: "Esc", comment: "Gestures, an iPad's keyboard: the Escape key"),
                       does: String(localized: "Pause", comment: "Gestures: what a two-finger tap or right click does during a sit")),
            SitGesture(how: String(localized: "Command-Delete", comment: "Gestures, an iPad's keyboard"),
                       does: String(localized: "Discard the sit, after asking", comment: "Gestures: what Command-Delete does during a sit: it pauses and asks before discarding")),
        ]
    }
}

/// A gesture as the guide lists it: the gesture in the serif's weight, what it does beneath.
struct SitGestureRow: View {
    let gesture: SitGesture

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(gesture.how)
                .fontWeight(.semibold)
            Text(gesture.does)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Settings › Gestures: every gesture on one page, for a meditator who's forgotten one.
struct GesturesView: View {
    var body: some View {
        PaletteForm {
            Section {
                ForEach(SitGestures.duringSit) { SitGestureRow(gesture: $0) }
            } header: {
                Text("During a sit", comment: "Settings, Gestures: the heading over the gestures of a sit")
            } footer: {
                Text(Hardware.isMac
                     ? String(localized: "Discarding pauses the sit first and asks; nothing is lost until you choose Discard. A discarded sit leaves no ring.", comment: "Settings, Gestures: under the gestures of a sit, about discarding")
                     : String(localized: "To discard a sit, pause it and choose Discard sit; it asks first, so nothing is lost by accident. A discarded sit leaves no ring.", comment: "Settings, Gestures: under the gestures of a sit, about discarding from the paused screen"))
            }
            Section {
                ForEach(SitGestures.afterSit) { SitGestureRow(gesture: $0) }
            } header: {
                Text("After a sit", comment: "Settings, Gestures: the heading over what works after the bell and the summary")
            }
            let keys = SitGestures.keyboard
            if !keys.isEmpty {
                Section {
                    ForEach(keys) { SitGestureRow(gesture: $0) }
                } header: {
                    Text("With a keyboard", comment: "Settings, Gestures, on an iPad: the heading over the keyboard shortcuts of a sit")
                }
            }
        }
        .navigationTitle(String(localized: "Gestures", comment: "Settings: the row, and the page it opens, listing every gesture; also the guide's section on them"))
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview {
    NavigationStack { GesturesView() }
}
