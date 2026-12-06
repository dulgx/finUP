import SwiftUI

/// Entry point for design-system galleries. Replaced by the real tab bar in Phase 03.
struct GalleryRootView: View {
    var body: some View {
        NavigationStack {
            List {
                NavigationLink("Components") { ComponentGalleryView() }
                NavigationLink("Tokens") { TokenGalleryView() }
            }
            .navigationTitle("SENDUP")
        }
    }
}
