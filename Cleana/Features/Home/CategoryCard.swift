import SwiftUI

/// Glass card summarizing one category after a scan. Opens the category on click.
struct CategoryCard: View {
    let category: CleanCategory
    let totalSize: Int64
    let selectedSize: Int64
    let itemCount: Int
    var isScanned = true
    var isScanning = false
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Image(systemSymbol: category.symbol)
                        .tile(color: category.color, size: 34)
                        .accessibilityHidden(true)
                    Spacer()
                    if selectedSize > 0 {
                        SizeBadge(size: selectedSize, isProminent: true)
                    }
                }
                VStack(alignment: .leading, spacing: 3) {
                    Text(category.title).font(.headline)
                    Text(detail)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(isHovered ? AnyShapeStyle(.tint.opacity(0.12)) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 20))
            .contentShape(.rect(cornerRadius: 20))
        }
        .buttonStyle(.plain)
        .glassEffect(.regular.interactive(), in: .rect(cornerRadius: 20))
        .onHover { isHovered = $0 }
        .animation(.smooth(duration: 0.2), value: isHovered)
    }

    private var detail: String {
        if isScanning { return "Scanning…" }
        if !isScanned { return "Not scanned yet" }
        return itemCount == 0 ? "Nothing found" : "\(itemCount == 1 ? "1 item" : "\(itemCount) items") · \(totalSize.byteText)"
    }
}
