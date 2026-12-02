import AwakenCore
import SwiftUI

struct RhythmWindow: Identifiable {
    enum Kind: String {
        case grogginess, morningLight, morningPeak, afternoonDip, caffeineCutoff, eveningPeak, windDown
    }

    let id: Kind
    let title: String
    let icon: String
    let tint: Color
    let hint: String
    let start: Int
    let end: Int?

    func isActive(at elapsed: Int) -> Bool {
        guard let end else { return false }
        return start <= elapsed && elapsed < end
    }
}

struct EnergyChart: View {
    let windows: [RhythmWindow]
    let wake: Int
    let elapsed: Int
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .caption2) private var plotHeadroom = 22.0

    private static let landmarks: [(Int, CGFloat)] = [
        (0, 0.72), (75, 0.65), (215, 0.21), (305, 0.31), (480, 0.65),
        (660, 0.32), (775, 0.44), (1010, 0.87), (1210, 0.92), (1440, 0.72)
    ]

    private var currentWindows: String {
        windows.filter { $0.isActive(at: elapsed) }.map(\.title).joined(separator: ", ")
    }

    var body: some View {
        VStack(spacing: 7) {
            GeometryReader { proxy in
                let width = max(0, proxy.size.width - 12)
                Canvas { context, size in
                    draw(in: context, size: size, width: width)
                }
                Text("NOW")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(NightPalette.canvas)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(NightPalette.sky, in: Capsule())
                    .position(
                        x: min(max(39, 6 + width * CGFloat(elapsed) / CGFloat(SleepMath.dayMinutes)), proxy.size.width - 39),
                        y: plotHeadroom / 2
                    )
            }
            .frame(height: 151 + plotHeadroom)

            let ticks = typeSize.isAccessibilitySize ? [0, 720, 1440] : [0, 360, 720, 1080, 1440]
            HStack(spacing: 0) {
                ForEach(ticks, id: \.self) { offset in
                    if offset != 0 { Spacer(minLength: 3) }
                    Text(SleepMath.formatTime(wake + offset))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(NightPalette.quiet)
                        .lineLimit(1)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Estimated energy over 24 hours")
        .accessibilityValue(
            currentWindows.isEmpty
                ? "Wake at \(SleepMath.formatTime(wake)). Now \(SleepMath.formatTime(wake + elapsed))."
                : "Wake at \(SleepMath.formatTime(wake)). Now \(SleepMath.formatTime(wake + elapsed)), \(currentWindows)."
        )
        .accessibilityIdentifier("energy-chart")
    }

    private func draw(in context: GraphicsContext, size: CGSize, width: CGFloat) {
        let top = CGFloat(plotHeadroom) + 4
        let bottom = size.height - 2
        let height = bottom - top

        func x(_ minute: Int) -> CGFloat { 6 + width * CGFloat(minute) / CGFloat(SleepMath.dayMinutes) }
        func y(_ fraction: CGFloat) -> CGFloat { top + height * fraction }

        let grid = Path { path in
            for row in [0.0, 0.25, 0.5, 0.75, 1.0] {
                path.move(to: CGPoint(x: x(0), y: y(row)))
                path.addLine(to: CGPoint(x: x(1440), y: y(row)))
            }
            for offset in stride(from: 0, through: 1440, by: 360) {
                path.move(to: CGPoint(x: x(offset), y: top))
                path.addLine(to: CGPoint(x: x(offset), y: bottom))
            }
        }
        context.stroke(grid, with: .color(NightPalette.line), lineWidth: 1)

        for window in windows {
            if let end = window.end {
                let isLight = window.id == .morningLight
                let band = CGRect(
                    x: x(window.start), y: isLight ? bottom - 4 : top,
                    width: x(end) - x(window.start), height: isLight ? 4 : height
                )
                context.fill(
                    Path(roundedRect: band, cornerRadius: 3),
                    with: .color(window.tint.opacity(isLight ? 0.85 : 0.12))
                )
            } else {
                let cutoff = Path { path in
                    path.move(to: CGPoint(x: x(window.start), y: top))
                    path.addLine(to: CGPoint(x: x(window.start), y: bottom))
                }
                context.stroke(cutoff, with: .color(window.tint.opacity(0.75)), style: StrokeStyle(dash: [3, 4]))
            }
        }

        var markerY = y(Self.landmarks[0].1)
        let curve = Path { path in
            path.move(to: CGPoint(x: x(0), y: markerY))
            for (start, end) in zip(Self.landmarks, Self.landmarks.dropFirst()) {
                let step = (x(end.0) - x(start.0)) / 3
                path.addCurve(
                    to: CGPoint(x: x(end.0), y: y(end.1)),
                    control1: CGPoint(x: x(start.0) + step, y: y(start.1)),
                    control2: CGPoint(x: x(end.0) - step, y: y(end.1))
                )
                if elapsed >= start.0 && elapsed <= end.0 {
                    let t = CGFloat(elapsed - start.0) / CGFloat(end.0 - start.0)
                    markerY = y(start.1 + (end.1 - start.1) * t * t * (3 - 2 * t))
                }
            }
        }

        var fill = curve
        fill.addLine(to: CGPoint(x: x(1440), y: bottom))
        fill.addLine(to: CGPoint(x: x(0), y: bottom))
        fill.closeSubpath()
        context.fill(fill, with: .linearGradient(
            Gradient(colors: [NightPalette.lavender.opacity(0.30), NightPalette.sky.opacity(0.02)]),
            startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: bottom)
        ))
        context.stroke(curve, with: .linearGradient(
            Gradient(colors: [NightPalette.lavender, NightPalette.sky, NightPalette.mint]),
            startPoint: CGPoint(x: x(0), y: 0), endPoint: CGPoint(x: x(1440), y: 0)
        ), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))

        let mark = x(elapsed)
        let now = Path { path in
            path.move(to: CGPoint(x: mark, y: top))
            path.addLine(to: CGPoint(x: mark, y: bottom))
        }
        context.stroke(now, with: .color(NightPalette.ink.opacity(0.68)), style: StrokeStyle(dash: [3, 4]))
        let dot = Path(ellipseIn: CGRect(x: mark - 4, y: markerY - 4, width: 8, height: 8))
        context.fill(dot, with: .color(NightPalette.ink))
        context.stroke(dot, with: .color(NightPalette.sky), lineWidth: 2)
    }
}
