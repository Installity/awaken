import SwiftUI
import WidgetKit

struct AwakenWidgetBackdrop: View {
    @Environment(\.widgetRenderingMode) private var renderingMode

    var body: some View {
        ZStack {
            if renderingMode == .fullColor {
                WidgetColors.canvas
                RadialGradient(
                    colors: [Color(red: 0.20, green: 0.24, blue: 0.45), WidgetColors.canvas],
                    center: .topTrailing, startRadius: 8, endRadius: 320
                )
                Canvas { context, size in
                    for (x, y, diameter) in Self.stars {
                        let star = CGRect(
                            x: size.width * x, y: size.height * y, width: diameter, height: diameter
                        )
                        context.fill(Path(ellipseIn: star), with: .color(WidgetColors.sky.opacity(0.42)))
                    }
                }
            }
        }
        .accessibilityHidden(true)
    }

    private static let stars: [(CGFloat, CGFloat, CGFloat)] = [
        (0.06, 0.18, 1.3), (0.14, 0.11, 1.5), (0.36, 0.07, 1), (0.47, 0.15, 1.4),
        (0.63, 0.06, 1), (0.76, 0.10, 1.3), (0.87, 0.17, 1.6), (0.95, 0.08, 1),
        (0.96, 0.35, 1), (0.08, 0.69, 1), (0.37, 0.89, 1), (0.94, 0.83, 1.3)
    ]
}

struct WidgetColors {
    static let canvas = Color(red: 0.038, green: 0.052, blue: 0.115)
    static let sky = Color(red: 0.651, green: 0.796, blue: 1)
    static let lavender = Color(red: 0.758, green: 0.709, blue: 1)
    static let mint = Color(red: 0.651, green: 0.890, blue: 0.827)
    static let amber = Color(red: 1, green: 0.827, blue: 0.619)
    static let coral = Color(red: 1, green: 0.722, blue: 0.696)

    let usesBackdrop: Bool

    var ink: Color { usesBackdrop ? Color(red: 0.953, green: 0.958, blue: 1) : .primary }
    var quiet: Color { usesBackdrop ? Color(red: 0.720, green: 0.765, blue: 0.879) : .secondary }
    var sky: Color { usesBackdrop ? Self.sky : .primary }
    var mint: Color { usesBackdrop ? Self.mint : .primary }
    var amber: Color { usesBackdrop ? Self.amber : .primary }
    var lavender: Color { usesBackdrop ? Self.lavender : .primary }
    var line: Color { sky.opacity(usesBackdrop ? 0.20 : 0.28) }

    func tint(_ kind: WidgetLayoutWindow.Kind) -> Color {
        guard usesBackdrop else { return .primary }
        switch kind {
        case .grogginess, .windDown, .melatonin: return Self.lavender
        case .morningLight: return Self.amber
        case .morningPeak: return Self.sky
        case .afternoonDip: return Self.coral
        case .eveningPeak: return Self.mint
        }
    }
}

struct WidgetNightPanel: View {
    let colors: WidgetColors

    var body: some View {
        if colors.usesBackdrop {
            ZStack {
                RadialGradient(
                    colors: [WidgetColors.lavender.opacity(0.25), WidgetColors.canvas.opacity(0.42)],
                    center: .center, startRadius: 1, endRadius: 82
                )
                Canvas { context, size in
                    var seed: UInt64 = 91
                    func coordinate() -> CGFloat {
                        seed = seed &* 6364136223846793005 &+ 1
                        return CGFloat(seed >> 48) / 65536
                    }
                    for _ in 0..<54 {
                        let x = coordinate() * size.width
                        let y = coordinate() * size.height
                        let diameter = 0.45 + coordinate() * 1.15
                        let star = CGRect(x: x, y: y, width: diameter, height: diameter)
                        context.fill(Path(ellipseIn: star), with: .color(colors.sky.opacity(0.18 + Double(diameter) * 0.15)))
                    }
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 13))
            .accessibilityHidden(true)
        }
    }
}
