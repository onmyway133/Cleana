import SFSafeSymbols
import SwiftUI

/// Glass card for a removal in progress: what it's doing, the item it's on, a bar, and Stop.
struct ProgressBanner: View {
    let title: String
    var detail: String = ""
    /// `nil` shows a spinner instead of a bar, for steps that can't count.
    var fraction: Double?
    var sizeText: String?
    var stop: (() -> Void)?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 12) {
                Image(systemSymbol: .trashFill)
                    .tile(color: .red, size: 30)
                    .symbolEffect(.pulse, isActive: true)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.headline)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    Text(detail.isEmpty ? " " : detail)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer(minLength: 8)
                if let stop {
                    Button("Stop", systemSymbol: .stopFill, action: stop)
                        .buttonStyle(.glass)
                        .buttonBorderShape(.capsule)
                        .help("Stop after the current item (⌘.)")
                }
            }
            HStack(spacing: 12) {
                if let fraction {
                    ProgressView(value: fraction)
                        .progressViewStyle(.linear)
                } else {
                    ProgressView()
                        .progressViewStyle(.linear)
                }
                if let sizeText {
                    Text(sizeText)
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .contentTransition(.numericText())
                        .fixedSize()
                }
            }
        }
        .padding(14)
        .glassEffect(.regular.tint(.red.opacity(0.08)), in: .rect(cornerRadius: 18))
        .animation(.smooth, value: fraction)
        .accessibilityElement(children: .combine)
    }
}

/// Glass card shown when a removal ends: what was freed, what failed, and Done.
struct ResultBanner: View {
    let title: String
    let detail: String
    var failureCount = 0
    var showFailures: (() -> Void)?
    let done: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemSymbol: failureCount > 0 ? .exclamationmarkTriangleFill : .checkmark)
                .tile(color: failureCount > 0 ? .orange : .green, size: 30)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(detail).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
            }
            Spacer(minLength: 8)
            if failureCount > 0, let showFailures {
                Button("Show Details", action: showFailures)
                    .buttonStyle(.glass)
                    .buttonBorderShape(.capsule)
            }
            Button("Done", systemSymbol: .checkmark, action: done)
                .buttonStyle(.glassProminent)
                .buttonBorderShape(.capsule)
        }
        .padding(14)
        .glassEffect(.regular.tint((failureCount > 0 ? Color.orange : .green).opacity(0.1)), in: .rect(cornerRadius: 18))
    }
}
