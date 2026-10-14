import SwiftUI

/// Capsule showing a byte size, tinted when there is something to clean.
struct SizeBadge: View {
    let size: Int64
    var isProminent = false

    var body: some View {
        Text(size.byteText)
            .font(.caption.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(isProminent ? AnyShapeStyle(.white) : AnyShapeStyle(.secondary))
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(isProminent ? AnyShapeStyle(.tint) : AnyShapeStyle(.quaternary), in: .capsule)
    }
}
