import AwakenCore
import SwiftUI
import WidgetKit

struct WidgetEnergyPlot: View {
    let wake: Int
    let elapsed: Int
    let current: WidgetLayoutWindow?
    let upcoming: [WidgetLayoutWindow]
    let colors: WidgetColors

    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .caption2) private var markerHeight: CGFloat = 15

    private static let day = SleepMath.dayMinutes
    private static let landmarks: [(minute: Int, level: CGFloat)] = [
        (0, 0.72), (75, 0.65), (215, 0.21), (305, 0.31), (480, 0.65),
        (660, 0.32), (775, 0.44), (1010, 0.87), (1210, 0.92), (1440, 0.72)
    ]

    private var minute: Int { min(Self.day, max(0, elapsed)) }
    private var clock: String { SleepMath.formatTime(wake + minute) }

    var body: some View {
        VStack(spacing: 4) {
            GeometryReader { geometry in
                let width = max(0, geometry.size.width - 10)
                let headroom = min(markerHeight, geometry.size.height / 2)
                let markerHalfWidth = min(21, geometry.size.width / 2)
                Canvas { context, size in
                    draw(in: context, width: width, top: headroom, bottom: size.height - 3)
                }
                WidgetKicker("Now", color: colors.sky)
                    .frame(width: markerHalfWidth * 2, height: headroom)
                    .position(
                        x: min(max(markerHalfWidth, x(minute, width: width)), geometry.size.width - markerHalfWidth),
                        y: headroom / 2
                    )
                    .widgetAccentable()
            }
            .frame(minHeight: 42)

            HStack(spacing: 0) {
                let ticks = typeSize.isAccessibilitySize ? [0, 720, 1440] : [0, 360, 720, 1080, 1440]
                ForEach(ticks, id: \.self) { offset in
                    if offset != 0 { Spacer(minLength: 4) }
                    Text(SleepMath.formatTime(wake + offset))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(colors.quiet)
                        .lineLimit(1)
                        .minimumScaleFactor(0.55)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Estimated energy over 24 hours")
        .accessibilityValue(description)
    }

    private var description: Text {
        let wakeTime = SleepMath.formatTime(wake)
        if let current {
            return Text("Wake at \(wakeTime). Now \(clock), \(Text(current.kind.title)).")
        }
        return Text("Wake at \(wakeTime). Now \(clock).")
    }

    private func x(_ minute: Int, width: CGFloat) -> CGFloat {
        5 + width * CGFloat(minute) / CGFloat(Self.day)
    }

    private func draw(in context: GraphicsContext, width: CGFloat, top: CGFloat, bottom: CGFloat) {
        guard width > 0, bottom > top else { return }
        func position(_ minute: Int) -> CGFloat { x(minute, width: width) }
        func y(_ level: CGFloat) -> CGFloat { top + (bottom - top) * level }

        let grid = Path { path in
            for level in [0.0, 0.33, 0.67, 1.0] {
                path.move(to: CGPoint(x: position(0), y: y(level)))
                path.addLine(to: CGPoint(x: position(Self.day), y: y(level)))
            }
            for offset in stride(from: 0, through: Self.day, by: 360) {
                path.move(to: CGPoint(x: position(offset), y: top))
                path.addLine(to: CGPoint(x: position(offset), y: bottom))
            }
        }
        context.stroke(grid, with: .color(colors.line), lineWidth: 1)

        func offset(_ date: Date) -> Int {
            SleepMath.wrapTime(SleepMath.minutesSinceMidnight(date) - wake)
        }

        func shade(_ from: Int, _ to: Int, color: Color, active: Bool) {
            guard from < to else { return }
            let bandTop = active ? top : y(0.42)
            let bounds = CGRect(
                x: position(from), y: bandTop, width: position(to) - position(from), height: bottom - bandTop
            )
            let band = Path(roundedRect: bounds, cornerRadius: 3)
            context.fill(band, with: .color(color.opacity(active ? 0.24 : 0.14)))
        }

        for window in upcoming.prefix(2) {
            let start = offset(window.start)
            let duration = SleepMath.wrapTime(offset(window.end) - start)
            // Don't paint tomorrow's windows in the already elapsed part of this chart.
            if start >= minute {
                shade(start, min(start + duration, Self.day), color: colors.tint(window.kind), active: false)
            }
        }
        if let current {
            let start = offset(current.start)
            let end = offset(current.end)
            let tint = colors.tint(current.kind)
            if start <= end {
                shade(start, end, color: tint, active: true)
            } else {
                shade(start, Self.day, color: tint, active: true)
                shade(0, end, color: tint, active: true)
            }
        }

        let curve = Path { path in
            path.move(to: CGPoint(x: position(0), y: y(Self.landmarks[0].level)))
            for (start, end) in zip(Self.landmarks, Self.landmarks.dropFirst()) {
                let step = (position(end.minute) - position(start.minute)) / 3
                path.addCurve(
                    to: CGPoint(x: position(end.minute), y: y(end.level)),
                    control1: CGPoint(x: position(start.minute) + step, y: y(start.level)),
                    control2: CGPoint(x: position(end.minute) - step, y: y(end.level))
                )
            }
        }

        var fill = curve
        fill.addLine(to: CGPoint(x: position(Self.day), y: bottom))
        fill.addLine(to: CGPoint(x: position(0), y: bottom))
        fill.closeSubpath()
        context.fill(fill, with: .linearGradient(
            Gradient(colors: [colors.lavender.opacity(0.28), colors.sky.opacity(0.03)]),
            startPoint: CGPoint(x: 0, y: top), endPoint: CGPoint(x: 0, y: bottom)
        ))
        context.stroke(curve, with: .linearGradient(
            Gradient(colors: [colors.lavender, colors.sky, colors.mint]),
            startPoint: CGPoint(x: position(0), y: 0), endPoint: CGPoint(x: position(Self.day), y: 0)
        ), style: StrokeStyle(lineWidth: 2, lineCap: .round))

        let mark = position(minute)
        let guide = Path { path in
            path.move(to: CGPoint(x: mark, y: top))
            path.addLine(to: CGPoint(x: mark, y: bottom))
        }
        context.stroke(guide, with: .color(colors.ink.opacity(0.78)), style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
        let dot = Path(ellipseIn: CGRect(x: mark - 3, y: y(level(at: minute)) - 3, width: 6, height: 6))
        context.fill(dot, with: .color(colors.ink))
    }

    private func level(at minute: Int) -> CGFloat {
        for (start, end) in zip(Self.landmarks, Self.landmarks.dropFirst()) where minute <= end.minute {
            let t = CGFloat(minute - start.minute) / CGFloat(end.minute - start.minute)
            return start.level + (end.level - start.level) * t * t * (3 - 2 * t)
        }
        return Self.landmarks.last?.level ?? 0.72
    }
}
