import AwakenCore
import SwiftUI
import WidgetKit

struct WidgetEnergyPlot: View {
    let wake: Int
    let elapsed: Int
    let current: WidgetLayoutWindow?
    let upcoming: [WidgetLayoutWindow]
    let colors: WidgetColors
    let compact: Bool

    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.locale) private var locale
    @ScaledMetric(relativeTo: .caption2) private var markerHeight: CGFloat = 15
    @ScaledMetric(relativeTo: .caption2) private var compactFontSize: CGFloat = 10

    private static let day = SleepMath.dayMinutes
    // These phases have fixed wake-relative offsets, independent of sleep need.
    private static let offsets = EnergySchedule.Offsets(needMinutes: SleepMath.defaultNeedMinutes)
    private static let bands: [(kind: WidgetLayoutWindow.Kind, window: EnergySchedule.Window)] = [
        (.morningPeak, offsets.morningPeak), (.afternoonDip, offsets.afternoonDip),
        (.eveningPeak, offsets.eveningPeak),
    ]
    private static let landmarks: [(minute: Int, level: CGFloat)] = {
        func phase(_ window: EnergySchedule.Window, edge: CGFloat, center: CGFloat) -> [(Int, CGFloat)] {
            [
                (window.startMinute, edge),
                ((window.startMinute + window.endMinute) / 2, center),
                (window.endMinute, edge),
            ]
        }

        return [(0, 0.72), (offsets.grogginess.endMinute / 2, 0.78)]
            + phase(offsets.morningPeak, edge: 0.35, center: 0.21)
            + phase(offsets.afternoonDip, edge: 0.56, center: 0.68)
            + phase(offsets.eveningPeak, edge: 0.35, center: 0.24)
            + [(1010, 0.87), (1210, 0.92), (day, 0.72)]
    }()

    init(
        wake: Int,
        elapsed: Int,
        current: WidgetLayoutWindow?,
        upcoming: [WidgetLayoutWindow],
        colors: WidgetColors,
        compact: Bool = false
    ) {
        self.wake = wake
        self.elapsed = elapsed
        self.current = current
        self.upcoming = upcoming
        self.colors = colors
        self.compact = compact
    }

    private var minute: Int { min(Self.day, max(0, elapsed)) }

    var body: some View {
        if compact {
            VStack(spacing: 1) {
                chart
                    .frame(height: 33)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Estimated energy over 24 hours")
                    .accessibilityValue(description)
                bandLabels
                    .frame(height: 24)
            }
        } else {
            fullPlot
        }
    }

    private var fullPlot: some View {
        VStack(spacing: 4) {
            chart.frame(minHeight: 42)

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

    private var chart: some View {
        GeometryReader { geometry in
            let width = max(0, geometry.size.width - 10)
            let headroom = min(compact ? 11 : markerHeight, geometry.size.height / 2)
            let markerHalfWidth = min(compact ? 14 : 21, geometry.size.width / 2)
            Canvas { context, size in
                draw(in: context, width: width, top: headroom + (compact ? 2 : 0), bottom: size.height - 3)
            }
            Group {
                if compact {
                    Text("Now")
                        .font(.system(size: min(compactFontSize, 9), weight: .semibold))
                        .foregroundStyle(colors.sky)
                        .lineLimit(1)
                        .minimumScaleFactor(0.55)
                } else {
                    WidgetKicker("Now", color: colors.sky)
                }
            }
            .frame(width: markerHalfWidth * 2, height: headroom)
            .position(
                x: min(max(markerHalfWidth, x(minute, width: width)), geometry.size.width - markerHalfWidth),
                y: headroom / 2
            )
            .widgetAccentable()
        }
    }

    private var bandLabels: some View {
        GeometryReader { geometry in
            let spacing: CGFloat = 4
            let cellWidth = max(0, (geometry.size.width - spacing * 2) / 3)
            HStack(spacing: spacing) {
                ForEach(Self.bands.indices, id: \.self) { index in
                    let band = Self.bands[index]
                    let first = clock(wake + band.window.startMinute)
                    let last = clock(wake + band.window.endMinute)
                    VStack(spacing: 0) {
                        Text(band.kind.title)
                            .font(.system(size: min(compactFontSize, 10.5), weight: .semibold))
                            .foregroundStyle(colors.tint(band.kind))
                        Text("\(first)–\(last)")
                            .font(.system(size: min(compactFontSize * 0.9, 9.5)).monospacedDigit())
                            .foregroundStyle(colors.ink)
                            .accessibilityLabel(Text("From \(first) to \(last)"))
                    }
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
                    .allowsTightening(true)
                    .frame(width: cellWidth, height: geometry.size.height)
                    .accessibilityElement(children: .combine)
                }
            }
        }
    }

    private func clock(_ minute: Int) -> String {
        // Format nominal clock minutes without letting a DST transition shift the labels.
        let date = Date(timeIntervalSinceReferenceDate: Double(SleepMath.wrapTime(minute) * 60))
        return date.formatted(Date.FormatStyle(time: .shortened, locale: locale, timeZone: .gmt))
    }

    private var description: Text {
        let wakeTime = compact ? clock(wake) : SleepMath.formatTime(wake)
        let now = compact ? clock(wake + minute) : SleepMath.formatTime(wake + minute)
        if let current {
            return Text("Wake at \(wakeTime). Now \(now), \(Text(current.kind.title)).")
        }
        return Text("Wake at \(wakeTime). Now \(now).")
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
            let bandTop = compact || active ? top : y(0.42)
            let bounds = CGRect(
                x: position(from), y: bandTop, width: position(to) - position(from), height: bottom - bandTop
            )
            let band = Path(roundedRect: bounds, cornerRadius: 3)
            let opacity = compact ? (active ? 0.30 : 0.20) : (active ? 0.24 : 0.14)
            context.fill(band, with: .color(color.opacity(opacity)))
        }

        if compact {
            for (kind, window) in Self.bands {
                let active = window.startMinute <= minute && minute < window.endMinute
                shade(window.startMinute, window.endMinute, color: colors.tint(kind), active: active)
            }
        } else {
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
        let radius: CGFloat = compact ? 2.5 : 3
        let dot = Path(ellipseIn: CGRect(
            x: mark - radius, y: y(level(at: minute)) - radius, width: radius * 2, height: radius * 2
        ))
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
