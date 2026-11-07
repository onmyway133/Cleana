import SwiftUI

/// Files of 100 MB and up in Documents, Desktop, Downloads, Movies, Music and Pictures.
struct LargeFilesView: View {
    @State private var store = ReviewStore.largeFiles

    var body: some View {
        ReviewPage(
            title: "Large Files",
            subtitle: "Files of 100 MB or more in your Documents, Desktop, Downloads, Movies, Music and Pictures.",
            symbol: .docFill,
            color: .pink,
            emptyText: "No files of 100 MB or more.",
            store: store
        )
    }
}
