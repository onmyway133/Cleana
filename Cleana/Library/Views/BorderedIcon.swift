import SFSafeSymbols
import SwiftUI

extension Image {
    /// White glyph on a colored rounded square, like System Settings.
    func tile(color: Color, size: CGFloat) -> some View {
        resizable()
            .scaledToFit()
            .fontWeight(.semibold)
            .foregroundStyle(.white)
            .padding(size * 0.2)
            .frame(width: size, height: size)
            .background(color.gradient, in: .rect(cornerRadius: size * 0.26, style: .continuous))
    }
}

extension Int64 {
    nonisolated var byteText: String { formatted(.byteCount(style: .file)) }
}
