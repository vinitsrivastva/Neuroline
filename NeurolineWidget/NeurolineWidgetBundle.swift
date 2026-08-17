import WidgetKit
import SwiftUI

@main
struct NeurolineWidgetBundle: WidgetBundle {
    var body: some Widget {
        PinnedThoughtsWidget()
        NeurolineLiveActivity()
    }
}
