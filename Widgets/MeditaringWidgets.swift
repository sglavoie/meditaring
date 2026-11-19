import SwiftUI
import WidgetKit

@main
struct MeditaringWidgets: WidgetBundle {
    var body: some Widget {
        TreeWidget()
        BeginSitControl()
        #if !targetEnvironment(macCatalyst)
        SitActivityWidget()
        #endif
    }
}
