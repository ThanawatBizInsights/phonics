import SwiftUI
import UIKit

@main
struct PhonicsPondApp: App {
    @State private var app: AppModel

    init() {
        Typeface.registerBundledFonts()
        // iPhone (landscape) uses the shorter compact canvas; iPad keeps the 1194 × 834 layout.
        CanvasSize.isCompact = UIDevice.current.userInterfaceIdiom == .phone
            || ProcessInfo.processInfo.arguments.contains("-compactLayout")
        _app = State(initialValue: AppModel())
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(app)
                .preferredColorScheme(.light)
                .statusBarHidden()
                .persistentSystemOverlays(.hidden)
        }
    }
}
