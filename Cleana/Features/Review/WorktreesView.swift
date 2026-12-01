import SwiftUI

/// Git worktrees AI agents and people leave behind, with whether each is merged, and the Derived Data built in it.
struct WorktreesView: View {
    @State private var store = ReviewStore.worktrees

    var body: some View {
        ReviewPage(
            title: "Worktrees",
            subtitle: "Merged ones are selected. Status is as of each repository's last fetch, and branches are kept.",
            symbol: .arrowTriangleheadBranch,
            color: .teal,
            emptyText: "No git worktrees besides your main checkouts.",
            store: store
        )
    }
}
