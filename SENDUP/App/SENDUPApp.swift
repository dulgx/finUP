import SwiftUI

@main
struct SENDUPApp: App {
    var body: some Scene {
        WindowGroup {
            // Phase 01: token gallery is the root screen until the Home module exists (Phase 03).
            TokenGalleryView()
        }
    }
}
