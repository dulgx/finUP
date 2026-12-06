import SwiftUI

@main
struct SENDUPApp: App {
    var body: some Scene {
        WindowGroup {
            // Design-system gallery is the root screen until the Home module exists (Phase 03).
            GalleryRootView()
        }
    }
}
