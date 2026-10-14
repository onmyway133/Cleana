import SFSafeSymbols
import SwiftUI

/// The animated sphere at the heart of the scan screen. Swirls slowly at rest,
/// churns while scanning or cleaning, and settles when done.
struct OrbView: View {
    let mode: Mode
    /// 0...1 while working, drawn as a ring around the orb.
    var progress: Double?
    var size: CGFloat = 260

    enum Mode: Equatable {
        case idle, scanning, cleaning, done

        var palette: [Color] {
            switch self {
            case .idle, .scanning: [.brand, .pink, .orange, .purple]
            case .cleaning: [.mint, .green, .teal, .cyan]
            case .done: [.green, .mint, .brand, .yellow]
            }
        }

        var speed: Double {
            switch self {
            case .idle, .done: 0.35
            case .scanning, .cleaning: 1.4
            }
        }

        var symbol: SFSymbol {
            switch self {
            case .idle: .sparkles
            case .scanning: .magnifyingglass
            case .cleaning: .trashFill
            case .done: .checkmark
            }
        }
    }

    var body: some View {
        TimelineView(.animation) { context in
            let time = context.date.timeIntervalSinceReferenceDate
            ZStack {
                glow(time)
                sphere(time)
                ring
                glyph
            }
            .frame(width: size, height: size)
        }
        .animation(.smooth(duration: 0.8), value: mode)
        .accessibilityElement()
        .accessibilityLabel(accessibilityText)
    }

    // MARK: - Layers

    private func glow(_ time: Double) -> some View {
        let pulse = mode.speed > 1 ? 0.06 * sin(time * 3) : 0.03 * sin(time)
        return Circle()
            .fill(mode.palette[0].opacity(0.35))
            .blur(radius: size * 0.18)
            .scaleEffect(1.1 + pulse)
    }

    private func sphere(_ time: Double) -> some View {
        ZStack {
            Circle().fill(mode.palette[0].opacity(0.55))
            ForEach(Array(mode.palette.enumerated()), id: \.offset) { index, color in
                blob(color: color, index: index, time: time)
            }
            highlight
        }
        .compositingGroup()
        .blur(radius: size * 0.05)
        .clipShape(.circle)
        .glassEffect(.clear, in: .circle)
        .shadow(color: mode.palette[0].opacity(0.4), radius: size * 0.08, y: size * 0.04)
    }

    private func blob(color: Color, index: Int, time: Double) -> some View {
        let phase = Double(index) * .pi / 2
        let t = time * mode.speed
        let radius = size * 0.22
        let x = cos(t + phase) * radius + sin(t * 0.7 + phase) * radius * 0.4
        let y = sin(t * 1.2 + phase) * radius
        return Circle()
            .fill(color)
            .frame(width: size * 0.62, height: size * 0.62)
            .offset(x: x, y: y)
            .blendMode(.plusLighter)
            .opacity(0.75)
    }

    /// Soft specular spot that makes the sphere read as round.
    private var highlight: some View {
        Ellipse()
            .fill(.white.opacity(0.45))
            .frame(width: size * 0.45, height: size * 0.28)
            .blur(radius: size * 0.06)
            .offset(x: -size * 0.12, y: -size * 0.26)
    }

    @ViewBuilder
    private var ring: some View {
        if let progress {
            Circle()
                .trim(from: 0, to: max(0.02, progress))
                .stroke(.white.opacity(0.9), style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .padding(-14)
                .shadow(color: .white.opacity(0.6), radius: 6)
                .animation(.smooth, value: progress)
        }
    }

    private var glyph: some View {
        Image(systemSymbol: mode.symbol)
            .font(.system(size: size * 0.22, weight: .semibold))
            .foregroundStyle(.white)
            .shadow(color: .black.opacity(0.2), radius: 8)
            .contentTransition(.symbolEffect(.replace))
            .symbolEffect(.pulse, isActive: mode == .scanning || mode == .cleaning)
    }

    private var accessibilityText: String {
        switch mode {
        case .idle: "Ready to scan"
        case .scanning: "Scanning"
        case .cleaning: "Cleaning"
        case .done: "Done"
        }
    }
}

#Preview {
    HStack(spacing: 60) {
        OrbView(mode: .idle, size: 160)
        OrbView(mode: .scanning, progress: 0.4, size: 160)
        OrbView(mode: .cleaning, progress: 0.7, size: 160)
    }
    .padding(60)
}

extension Color {
    /// Cleana's fixed brand color, independent of the system accent.
    static let brand = Color("AccentColor")
}
