import AppIntents
import SwiftUI
import WidgetKit

/// A Control Center, Lock Screen or Action button control that opens the app straight into a sit.
struct BeginSitControl: ControlWidget {
    var body: some ControlWidgetConfiguration {
        StaticControlConfiguration(kind: "beginSit") {
            ControlWidgetButton(action: StartSitIntent()) {
                Label("Begin a Sit", systemImage: "circle.circle")
            }
        }
        .displayName("Begin a Sit")
        .description("Opens Meditaring and begins a sit with the practice sat last.")
    }
}
