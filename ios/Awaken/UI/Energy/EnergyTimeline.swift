import AwakenCore
import SwiftUI

struct EnergyTimeline: View {
    enum ScrollTarget {
        case now, wake
    }

    let curve: EnergyCurve
    let points: [EnergyCurve.Point]
    let clock: EnergyClock
    let now: Int?
    let select: (EnergyCurve.Window) -> Void

    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .caption) private var hourHeight = 60.0
    @ScaledMetric(relativeTo: .caption) private var axisWidth = 62.0
    @ScaledMetric(relativeTo: .caption) private var calloutWidth = 136.0

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                AwakenKicker(text: "Energy estimate")
                Spacer()
                Text("Local time")
                    .font(.caption)
                    .foregroundStyle(NightPalette.quiet)
            }
            .padding(.horizontal, 8)

            GeometryReader { proxy in
                let layout = Plot(
                    width: proxy.size.width, height: proxy.size.height,
                    axis: min(axisWidth, proxy.size.width * 0.29),
                    pillWidth: min(calloutWidth, proxy.size.width * 0.57)
                )
                let pins = pinPositions(in: layout)
                ZStack(alignment: .topLeading) {
                    Canvas { context, _ in
                        draw(in: context, layout: layout, pins: pins)
                    }
                    .accessibilityHidden(true)
                    .allowsHitTesting(false)

                    scrollAnchor(.wake, at: layout.y(curve.schedule.wakeMinutes) - hourHeight)
                    if let now {
                        scrollAnchor(.now, at: layout.y(now))
                    }

                    let tickStep = typeSize.isAccessibilitySize ? 360 : 180
                    ForEach(Array(stride(from: 0, through: SleepMath.dayMinutes, by: tickStep)), id: \.self) { hour in
                        if now.map({ abs(layout.y($0) - layout.y(hour)) > hourHeight / 2 }) ?? true {
                            Text(clock.hour(hour))
                                .font(.caption.monospacedDigit().weight(.medium))
                                .foregroundStyle(NightPalette.quiet)
                                .position(x: layout.axis / 2, y: layout.y(hour))
                                .accessibilityHidden(true)
                                .allowsHitTesting(false)
                        }
                    }

                    if let now {
                        VStack(spacing: 1) {
                            Text("NOW").font(.caption2.bold()).tracking(0.8)
                            Text(clock.time(now)).font(.caption2.monospacedDigit().weight(.semibold))
                        }
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, 3)
                        .padding(.vertical, 4)
                        .background(NightPalette.raised, in: RoundedRectangle(cornerRadius: 8))
                        .foregroundStyle(NightPalette.ink)
                        .frame(width: layout.axis)
                        .position(x: layout.axis / 2, y: layout.y(now))
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel("Now, \(clock.time(now))")
                        .accessibilityIdentifier("energy-now")
                    }

                    ForEach(pins, id: \.window.id) { pin in
                        callout(pin.window, width: layout.pillWidth)
                            .position(pin.center)
                    }
                }
            }
            .frame(height: hourHeight * 25)
            .background {
                RoundedRectangle(cornerRadius: 22)
                    .fill(.linearGradient(colors: [NightPalette.panel, NightPalette.canvas],
                                          startPoint: .top, endPoint: .bottom))
                    .strokeBorder(NightPalette.line, lineWidth: 1)
            }
        }
    }

    private func callout(_ window: EnergyCurve.Window, width: CGFloat) -> some View {
        let kind = window.id
        return Button {
            select(window)
        } label: {
            VStack(spacing: 2) {
                Text(kind.callout)
                    .font((kind.isHighlight ? Font.subheadline : .caption).weight(.bold))
                Text(clock.time(curve.minute(of: window.anchorOffset)))
                    .font(.caption2.monospacedDigit().weight(.semibold))
                    .foregroundStyle(kind.isHighlight ? kind.tint : NightPalette.quiet)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .frame(minHeight: 44)
            .frame(width: width)
            .foregroundStyle(NightPalette.ink)
            .background {
                Capsule()
                    .fill(NightPalette.panel)
                    .overlay {
                        Capsule().fill(kind.tint.opacity(kind.isHighlight ? 0.17 : 0.05))
                    }
            }
            .overlay {
                Capsule().strokeBorder(kind.tint.opacity(kind.isHighlight ? 0.75 : 0.38), lineWidth: 1)
            }
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(kind.title), \(clock.range(for: window, on: curve))")
        .accessibilityHint("Opens a tip for this window")
        .accessibilityIdentifier("energy-\(kind.rawValue)")
    }

    private func scrollAnchor(_ target: ScrollTarget, at y: CGFloat) -> some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: max(0, y))
            Color.clear.frame(height: 1).id(target)
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }

    private struct Plot {
        let width: CGFloat
        let height: CGFloat
        let axis: CGFloat
        let pillWidth: CGFloat

        private var margin: CGFloat { height / 50 }

        func y(_ minute: Int) -> CGFloat {
            margin + (height - 2 * margin) * CGFloat(minute) / CGFloat(SleepMath.dayMinutes)
        }

        func x(_ level: Double) -> CGFloat {
            let span = max(0, width - axis - 43)
            return axis + 13 + span * CGFloat(level)
        }
    }

    private struct Pin {
        let window: EnergyCurve.Window
        let anchor: CGPoint
        let center: CGPoint
    }

    private func pinPositions(in layout: Plot) -> [Pin] {
        let windows = curve.annotations.enumerated().sorted { lhs, rhs in
            let left = curve.minute(of: lhs.element.anchorOffset)
            let right = curve.minute(of: rhs.element.anchorOffset)
            return left == right ? lhs.offset < rhs.offset : left < right
        }
        let half = layout.pillWidth / 2
        let gap = typeSize.isAccessibilitySize ? hourHeight * 1.3 : max(48, hourHeight * 0.78)
        let bottom = layout.height - gap / 2
        var positions: [Pin] = []
        for (index, entry) in windows.enumerated() {
            let window = entry.element
            let minute = curve.minute(of: window.anchorOffset)
            let anchor = CGPoint(x: layout.x(curve.energy(at: minute)), y: layout.y(minute))
            let lower = (positions.last?.center.y ?? -gap / 2) + gap
            let upper = bottom - CGFloat(windows.count - 1 - index) * gap
            let y = min(max(anchor.y, lower), upper)
            let side: CGFloat = anchor.x > (layout.axis + layout.width) / 2 ? -1 : 1
            let x = min(max(anchor.x + side * (half + 10), layout.axis + half + 4), layout.width - half - 6)
            positions.append(Pin(window: window, anchor: anchor, center: CGPoint(x: x, y: y)))
        }
        return positions
    }

    private func draw(in context: GraphicsContext, layout: Plot, pins: [Pin]) {
        let grid = Path { path in
            path.move(to: CGPoint(x: layout.axis, y: layout.y(0)))
            path.addLine(to: CGPoint(x: layout.axis, y: layout.y(SleepMath.dayMinutes)))
            for minute in stride(from: 0, through: SleepMath.dayMinutes, by: 180) {
                path.move(to: CGPoint(x: layout.axis, y: layout.y(minute)))
                path.addLine(to: CGPoint(x: layout.width - 10, y: layout.y(minute)))
            }
        }
        context.stroke(grid, with: .color(NightPalette.line), lineWidth: 1)

        let line = Path { path in
            for (index, point) in points.enumerated() {
                let location = CGPoint(x: layout.x(point.level), y: layout.y(point.minute))
                if index == 0 { path.move(to: location) } else { path.addLine(to: location) }
            }
        }
        var fill = line
        fill.addLine(to: CGPoint(x: layout.axis, y: layout.y(SleepMath.dayMinutes)))
        fill.addLine(to: CGPoint(x: layout.axis, y: layout.y(0)))
        fill.closeSubpath()
        context.fill(fill, with: .linearGradient(
            Gradient(colors: [NightPalette.lavender.opacity(0.025), NightPalette.sky.opacity(0.26)]),
            startPoint: CGPoint(x: layout.axis, y: 0), endPoint: CGPoint(x: layout.width, y: 0)
        ))

        let color = GraphicsContext.Shading.linearGradient(
            Gradient(stops: [
                .init(color: NightPalette.lavender, location: 0),
                .init(color: NightPalette.sky, location: 0.42),
                .init(color: NightPalette.coral, location: 0.62),
                .init(color: NightPalette.mint, location: 0.77),
                .init(color: NightPalette.lavender, location: 1)
            ]),
            startPoint: .zero, endPoint: CGPoint(x: 0, y: layout.height)
        )
        context.drawLayer { glow in
            glow.addFilter(.blur(radius: 7))
            glow.stroke(line, with: color, lineWidth: 7)
        }
        context.stroke(line, with: color, style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))

        for pin in pins {
            let connector = Path { path in
                path.move(to: pin.anchor)
                path.addLine(to: pin.center)
            }
            context.stroke(connector, with: .color(pin.window.id.tint.opacity(0.62)), lineWidth: 1)
            context.fill(dot(at: pin.anchor, radius: 2.5), with: .color(pin.window.id.tint))
        }

        if let now {
            let marker = CGPoint(x: layout.x(curve.energy(at: now)), y: layout.y(now))
            let rule = Path { path in
                path.move(to: CGPoint(x: layout.axis, y: marker.y))
                path.addLine(to: CGPoint(x: layout.width - 8, y: marker.y))
            }
            context.stroke(rule, with: .color(NightPalette.ink.opacity(0.65)), style: StrokeStyle(dash: [3, 4]))
            context.fill(dot(at: marker, radius: 6), with: .color(NightPalette.canvas))
            context.fill(dot(at: marker, radius: 4), with: .color(NightPalette.ink))
        }
    }

    private func dot(at point: CGPoint, radius: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: point.x - radius, y: point.y - radius, width: radius * 2, height: radius * 2))
    }
}
