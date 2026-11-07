import SwiftUI

/// Every app's cache folder in `~/Library/Caches` that the dev tool pages don't already clean.
struct AppCachesView: View {
    @State private var store = ReviewStore.appCaches

    var body: some View {
        ReviewPage(
            title: "App Caches",
            subtitle: "Cache folders apps rebuild when they need them. Open apps are skipped.",
            symbol: .shippingboxFill,
            color: .purple,
            emptyText: "No app caches over 1 MB.",
            store: store
        )
    }
}
