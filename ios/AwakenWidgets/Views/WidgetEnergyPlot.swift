import AwakenCore
import SwiftUI
import WidgetKit

struct WidgetEnergyPlot: View {
    let axis: WidgetEnergyAxis
    let elapsed: Int
    let current: WidgetLayoutWindow?
    let colors: WidgetColors
    let compact: Bool

    @Environment(\.locale) private var locale
    @ScaledMetric(relativeTo: .caption2) private var labelSize: CGFloat = 10

    private static let day = SleepMath.dayMinutes
    private static let labeledHours = [6, 10, 14, 18, 22]
    private static let landmarks: [(minute: Int, level: CGFloat)] = {
        let bands = WidgetEnergyAxis.bands
        func phase(_ band: WidgetEnergyAxis.Band, edge: CGFloat, center: CGFloat) -> [(Int, CGFloat)] {
            [(band.offsets.startMinute, edge), (band.midpoint, center), (band.offsets.endMinute, edge)]
        }

        return [(0, 0.72), (45, 0.78)]
            + phase(bands[0], edge: 0.35, center: 0.21)
            + phase(bands[1], edge: 0.56, center: 0.68)
            + phase(bands[2], edge: 0.35, center: 0.24)
            + [(1010, 0.87), (1210, 0.92), (day, 0.72)]
    }()

    init(
        wake: Int,
        elapsed: Int,
        current: WidgetLayoutWindow?,
        colors: WidgetColors,
        compact: Bool = false
    ) {
        self.axis = WidgetEnergyAxis(wakeMinutes: wake)
        self.elapsed = elapsed
        self.current = current
        self.colors = colors
        self.compact = compact
    }

    private var minute: Int { SleepMath.wrapTime(elapsed) }
    private var clockStyle: Date.FormatStyle {
        Date.FormatStyle(locale: locale, timeZone: .gmt)
    }

    var body: some View {
        GeometryReader { geometry in
            let frame = PlotFrame(size: geometry.size)
            let fontSize = max(2, min(labelSize, compact ? 9 : 12, frame.height / 11))
            let tagHeight = ceil(fontSize * 2.45)
            let labels = axis.labelPositions(minimumGap: Int(ceil(tagHeight * CGFloat(Self.day) / max(1, frame.height))))
            ZStack {
                Canvas { context, _ in
                    draw(in: context, frame: frame, labels: labels)
                }
                ForEach(Self.labeledHours, id: \.self) { hour in
                    let style = clockStyle.hour(.defaultDigits(amPM: .narrow))
                    let label = clockDate(hour * 60).formatted(style).filter { !$0.isWhitespace }
                    Text(label)
                        .font(.system(size: fontSize, weight: .medium).monospacedDigit())
                        .foregroundStyle(colors.quiet)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .frame(width: frame.axisWidth, alignment: .trailing)
                        .position(x: frame.axisWidth / 2, y: frame.y(axis.position(clockMinute: hour * 60)))
                }
                ForEach(WidgetEnergyAxis.bands.indices, id: \.self) { index in
                    let band = WidgetEnergyAxis.bands[index]
                    let kind = WidgetLayoutWindow.Kind(band.kind)
                    let time = clockDate(axis.wakeMinutes + band.midpoint)
                    let style = clockStyle.hour(.defaultDigits(amPM: .narrow)).minute()
                    let label = time.formatted(style).filter { !$0.isWhitespace }
                    VStack(spacing: 0) {
                        Text(kind == .afternoonDip ? "Dip" : "Peak")
                            .font(.system(size: fontSize, weight: .semibold))
                        Text(label)
                            .font(.system(size: fontSize - 1, weight: .medium).monospacedDigit())
                    }
                    .foregroundStyle(colors.tint(kind))
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                    .frame(width: frame.tagWidth)
                    .position(x: frame.tagX, y: frame.y(labels[index]))
                }
            }
            .clipped()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Estimated energy over 24 hours")
        .accessibilityValue(description)
    }

    private var description: Text {
        let format = clockStyle.hour().minute()
        let wakeTime = clockDate(axis.wakeMinutes).formatted(format)
        let now = clockDate(axis.wakeMinutes + minute).formatted(format)
        var spoken = Text("Wake at \(wakeTime). Now \(now).")
        if let current {
            spoken = Text("Wake at \(wakeTime). Now \(now), \(Text(current.kind.title)).")
        }
        for band in WidgetEnergyAxis.bands {
            let kind = WidgetLayoutWindow.Kind(band.kind)
            let start = clockDate(axis.wakeMinutes + band.offsets.startMinute).formatted(format)
            let end = clockDate(axis.wakeMinutes + band.offsets.endMinute).formatted(format)
            spoken = Text("\(spoken) \(Text(kind.title)) from \(start) to \(end).")
        }
        return spoken
    }

    private func clockDate(_ minute: Int) -> Date {
        // Use nominal clock minutes so DST doesn't move labels or the plot's fixed axis.
        Date(timeIntervalSinceReferenceDate: Double(SleepMath.wrapTime(minute) * 60))
    }

    private func draw(in context: GraphicsContext, frame: PlotFrame, labels: [Int]) {
        guard frame.height > 0, frame.plotWidth > 0 else { return }
        let grid = Path { path in
            for hour in stride(from: 0, to: 24, by: 2) {
                let y = frame.y(axis.position(clockMinute: hour * 60))
                path.move(to: CGPoint(x: frame.leading - 2, y: y))
                path.addLine(to: CGPoint(x: frame.leading + (Self.labeledHours.contains(hour) ? 2 : 1), y: y))
            }
        }
        context.stroke(grid, with: .color(colors.quiet.opacity(0.42)), lineWidth: 1)

        func shade(from: Int, to: Int, color: Color) {
            guard from < to else { return }
            let y = frame.y(from)
            let band = CGRect(x: frame.leading, y: y, width: frame.plotWidth, height: frame.y(to) - y)
            context.fill(Path(roundedRect: band, cornerRadius: 3), with: .color(color))
        }

        for (index, band) in WidgetEnergyAxis.bands.enumerated() {
            let kind = WidgetLayoutWindow.Kind(band.kind)
            let start = axis.position(afterWake: band.offsets.startMinute)
            let end = start + band.offsets.endMinute - band.offsets.startMinute
            let active = band.offsets.startMinute <= minute && minute < band.offsets.endMinute
            let tint = colors.tint(kind).opacity(active ? 0.19 : 0.10)
            shade(from: start, to: min(end, Self.day), color: tint)
            shade(from: 0, to: max(0, end - Self.day), color: tint)
            let anchor = axis.position(afterWake: band.midpoint)
            if anchor != labels[index] {
                let leader = Path { path in
                    path.move(to: CGPoint(x: frame.trailing - 2, y: frame.y(anchor)))
                    path.addLine(to: CGPoint(x: frame.trailing + 2, y: frame.y(labels[index])))
                }
                context.stroke(leader, with: .color(colors.tint(kind).opacity(0.65)), lineWidth: 0.75)
            }
        }

        let curve = Path { path in
            // The 10-minute step is at most ~2 pt tall, including in the large widget.
            for time in stride(from: 0, through: Self.day, by: 10) {
                let wakeOffset = axis.wakeOffset(at: time)
                let point = CGPoint(x: frame.x(level(at: wakeOffset)), y: frame.y(time))
                if time == 0 {
                    path.move(to: point)
                } else {
                    path.addLine(to: point)
                }
            }
        }
        context.stroke(curve, with: .linearGradient(
            Gradient(stops: [
                .init(color: colors.lavender, location: 0.18),
                .init(color: colors.tint(.afternoonDip), location: 0.6),
                .init(color: colors.amber, location: 0.8),
            ]),
            startPoint: CGPoint(x: frame.x(1), y: 0),
            endPoint: CGPoint(x: frame.x(0), y: 0)
        ), style: StrokeStyle(lineWidth: compact ? 2.5 : 3.5, lineCap: .round, lineJoin: .round))

        let mark = CGPoint(x: frame.x(level(at: minute)), y: frame.y(axis.position(afterWake: minute)))
        let guide = Path { path in
            let length: CGFloat = compact ? 7 : 11
            path.move(to: CGPoint(x: max(frame.leading, mark.x - length), y: mark.y))
            path.addLine(to: CGPoint(x: min(frame.trailing, mark.x + length), y: mark.y))
        }
        context.stroke(guide, with: .color(colors.ink.opacity(0.85)), style: StrokeStyle(lineWidth: 1, lineCap: .round))
        let radius: CGFloat = compact ? 2.5 : 3
        let dot = CGRect(x: mark.x - radius, y: mark.y - radius, width: radius * 2, height: radius * 2)
        context.fill(Path(ellipseIn: dot), with: .color(colors.ink))
    }

    private func level(at minute: Int) -> CGFloat {
        for (start, end) in zip(Self.landmarks, Self.landmarks.dropFirst()) where minute <= end.minute {
            let t = CGFloat(minute - start.minute) / CGFloat(end.minute - start.minute)
            return start.level + (end.level - start.level) * t * t * (3 - 2 * t)
        }
        return 0.72
    }

    private struct PlotFrame {
        let size: CGSize

        var height: CGFloat { max(0, size.height - 26) }
        var axisWidth: CGFloat { size.width * 0.28 }
        var tagWidth: CGFloat { size.width * 0.32 }
        var tagX: CGFloat { size.width - tagWidth / 2 }
        var leading: CGFloat { axisWidth + 5 }
        var trailing: CGFloat { size.width - tagWidth - 2 }
        var plotWidth: CGFloat { trailing - leading }

        func x(_ level: CGFloat) -> CGFloat {
            leading + 2 + max(0, plotWidth - 4) * (1 - level)
        }

        func y(_ minute: Int) -> CGFloat {
            (size.height - height) / 2 + height * CGFloat(minute) / CGFloat(SleepMath.dayMinutes)
        }
    }
}
