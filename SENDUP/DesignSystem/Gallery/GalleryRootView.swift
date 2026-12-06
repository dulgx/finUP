import SwiftUI

/// Design-system galleries. Reachable from Профайл → Хөгжүүлэгч in DEBUG builds.
struct GalleryRootView: View {
    /// True when pushed inside an existing NavigationStack.
    var embedded = false

    var body: some View {
        if embedded {
            list
        } else {
            NavigationStack { list }
        }
    }

    private var list: some View {
        List {
            NavigationLink("Components") { ComponentGalleryView() }
            NavigationLink("Tokens") { TokenGalleryView() }
        }
        .navigationTitle("Design system")
    }
}
