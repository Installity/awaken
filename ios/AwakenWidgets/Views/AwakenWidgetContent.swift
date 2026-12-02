import AwakenCore
import SwiftUI
import WidgetKit

struct AwakenWidgetContent: View {
    let family: WidgetFamily
    let content: WidgetLayoutContent

    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.showsWidgetContainerBackground) private var showsBackground
    @Environment(\.locale) private var locale

    private static let homeURL = URL(string: "awaken://home")!
    private static let scheduleURL = URL(string: "awaken://schedule")!

    private var colors: WidgetColors {
        WidgetColors(usesBackdrop: renderingMode == .fullColor && showsBackground)
    }

    var body: some View {
        Group {
            switch family {
            case .systemMedium, .systemLarge:
                rhythmCard(large: family == .systemLarge)
                    .widgetURL(Self.scheduleURL)
            default:
                small.widgetURL(Self.homeURL)
            }
        }
    }

    private var small: some View {
        VStack(spacing: 4) {
            auroraHeadline
            GeometryReader { geometry in
                let diameter = max(0, min(geometry.size.width, geometry.size.height))
                ZStack {
                    WidgetDebtRing(progress: debtProgress, colors: colors)
                    // Reserve an inscribed text box clear of the progress stroke.
                    debtAmount(.title2)
                        .frame(width: diameter * 0.66, height: diameter * 0.33)
                }
                .frame(width: diameter, height: diameter)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            (content.debtMinutes == nil ? Text("Log a night") : Text("Sleep debt · \(Text(debtStatus))"))
                .font(.caption.weight(.semibold))
                .foregroundStyle(colors.quiet)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
        .padding(3)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background { WidgetNightPanel(colors: colors) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(content.debtMinutes == nil ? "Log a night to see your rhythm" : "Sleep debt"))
        .accessibilityValue(debtDescription)
    }

    private func rhythmCard(large: Bool) -> some View {
        GeometryReader { geometry in
            let gap: CGFloat = large ? 9 : 6
            let width = max(0, geometry.size.width - 2 * gap)
            HStack(spacing: gap) {
                rhythmSummary(large: large)
                    .dynamicTypeSize(...(large ? .accessibility5 : .xxLarge))
                    .frame(width: width * 0.39)
                if let wake = content.wakeMinutes, let elapsed = content.elapsedMinutes {
                    WidgetEnergyPlot(
                        wake: wake, elapsed: elapsed, current: content.current, upcoming: content.next,
                        colors: colors, compact: !large
                    )
                    .frame(width: width * 0.30)
                    ViewThatFits(in: .vertical) {
                        windowsPanel(large: large)
                            .fixedSize(horizontal: false, vertical: true)
                        windowsPanel(large: large)
                            .fixedSize(horizontal: false, vertical: true)
                            .dynamicTypeSize(...(large ? .xxxLarge : .large))
                    }
                    .frame(width: width * 0.31)
                    .frame(maxHeight: .infinity, alignment: .topLeading)
                } else {
                    Text("Log a night to see your rhythm")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(colors.quiet)
                        .multilineTextAlignment(.center)
                        .minimumScaleFactor(0.55)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func rhythmSummary(large: Bool) -> some View {
        VStack(alignment: .leading, spacing: large ? 8 : 4) {
            auroraHeadline
            GeometryReader { geometry in
                let size = max(0, min(geometry.size.width, geometry.size.height))
                Image(systemName: isNight ? "moon.stars.fill" : "sun.max.fill")
                    .font(.system(size: size * 0.69, weight: .medium))
                    .foregroundStyle(isNight ? colors.lavender : colors.amber)
                    .shadow(color: colors.usesBackdrop ? (isNight ? colors.lavender : colors.amber).opacity(0.7) : .clear,
                            radius: size * 0.19)
                    .widgetAccentable()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .accessibilityHidden(true)
            }
            if let bedtime = content.bedtime, let cutoff = content.caffeineCutoff, let wake = content.wakeMinutes {
                VStack(alignment: .leading, spacing: 1) {
                    WidgetKicker(isNight ? "Usual wake" : "Caffeine cutoff", color: colors.sky)
                    Group {
                        if isNight {
                            clock(nextWake(wake))
                        } else {
                            clock(cutoff)
                        }
                    }
                    .font(.caption.weight(.semibold).monospacedDigit())
                    .foregroundStyle(colors.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                }
                .accessibilityElement(children: .combine)

                let wakeDate = nextWake(wake)
                let wakeIsNext = wakeDate < bedtime
                let next = wakeIsNext ? wakeDate : bedtime
                HStack(spacing: 4) {
                    Image(systemName: wakeIsNext ? "alarm.fill" : "bed.double.fill")
                        .accessibilityHidden(true)
                    clock(next)
                        .monospacedDigit()
                }
                .font(.caption2.weight(.bold))
                .foregroundStyle(colors.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.55)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .background(colors.lavender.opacity(0.24), in: Capsule())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(wakeIsNext ? Text("Usual wake \(clock(next))") : Text("Bedtime \(clock(next))"))
            }
        }
        .padding(large ? 10 : 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background { WidgetNightPanel(colors: colors) }
    }

    private var isNight: Bool {
        let hour = Calendar.current.component(.hour, from: content.date)
        return hour < 6 || hour >= 18
    }

    private var headline: LocalizedStringKey {
        guard content.debtMinutes != nil else { return "Find your rhythm" }
        switch content.current?.kind {
        case .morningPeak, .eveningPeak: return "Peak focus"
        case .afternoonDip: return "Take a breather"
        case .windDown: return "Wind down"
        case .grogginess, .morningLight: return "Ease into the day"
        case nil: return isNight ? "Night rhythm" : "Find your flow"
        }
    }

    private var auroraHeadline: some View {
        Text(headline)
            .font(.system(.subheadline, design: .rounded, weight: .bold))
            .foregroundStyle(colors.ink)
            .lineLimit(2)
            .minimumScaleFactor(0.5)
            .accessibilityAddTraits(.isHeader)
    }

    private func windowsPanel(large: Bool) -> some View {
        VStack(alignment: .leading, spacing: large ? 10 : 4) {
            if let current = content.current {
                VStack(alignment: .leading, spacing: 1) {
                    WidgetKicker("Now", color: colors.sky)
                    windowDetails(current)
                }
            }
            VStack(alignment: .leading, spacing: 1) {
                WidgetKicker("Up next", color: colors.sky)
                ForEach(Array(content.next.prefix(2).enumerated()), id: \.offset) { _, window in
                    windowDetails(window)
                }
            }
            if large, let caffeine = content.caffeineCutoff {
                VStack(alignment: .leading, spacing: 1) {
                    WidgetKicker("Caffeine cutoff", color: colors.amber)
                    clock(caffeine)
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(colors.quiet)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                }
                .accessibilityElement(children: .combine)
            }
            VStack(alignment: .leading, spacing: 1) {
                WidgetKicker("Sleep debt", color: colors.quiet)
                debtAmount(.caption)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Sleep debt")
            .accessibilityValue(debtDescription)
            .widgetDebtLink(Self.homeURL)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func windowDetails(_ window: WidgetLayoutWindow) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(window.kind.title)
                .font(.caption2.weight(.semibold))
                .foregroundStyle(colors.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.50)
            let style = Date.FormatStyle.dateTime.hour().minute().locale(locale)
            let range = Calendar.current.isDate(window.start, inSameDayAs: window.end)
                ? (window.start..<window.end).formatted(.interval.hour().minute().locale(locale))
                : "\(window.start.formatted(style))–\(window.end.formatted(style))"
            Text(range)
                .font(.caption2.monospacedDigit())
                .foregroundStyle(colors.tint(window.kind))
                .lineLimit(1)
                .minimumScaleFactor(0.50)
        }
        .accessibilityElement(children: .combine)
    }

    private func clock(_ date: Date) -> Text {
        Text(date, format: .dateTime.hour().minute().locale(locale))
    }

    private func nextWake(_ minutes: Int) -> Date {
        Calendar.current.nextDate(
            after: content.date,
            matching: DateComponents(hour: minutes / 60, minute: minutes % 60, second: 0),
            matchingPolicy: .nextTime
        ) ?? content.date
    }

    private var debtProgress: CGFloat {
        min(1, max(0, CGFloat(content.debtMinutes ?? 0) / CGFloat(max(1, content.goalMinutes))))
    }

    private var debtStatus: LocalizedStringKey {
        guard let debt = content.debtMinutes else { return "Unlogged" }
        return debt == 0 ? "Balanced" : "Behind"
    }

    private var debtDescription: Text {
        guard let debt = content.debtMinutes else { return Text("No nights logged") }
        let duration = Duration.seconds(debt * 60).formatted(
            .units(allowed: [.hours, .minutes], width: .wide)
        )
        return Text("\(duration). \(Text(debtStatus)).")
    }

    private func debtAmount(_ font: Font) -> some View {
        Text(content.debtMinutes.map(SleepMath.formatDuration) ?? "—")
            .font(font.weight(.bold))
            .monospacedDigit()
            .foregroundStyle(colors.ink)
            .lineLimit(1)
            .minimumScaleFactor(0.50)
            .allowsTightening(true)
    }
}

extension WidgetLayoutWindow.Kind {
    var title: LocalizedStringKey {
        switch self {
        case .grogginess: "Grogginess"
        case .morningLight: "Morning light"
        case .morningPeak: "Morning peak"
        case .afternoonDip: "Afternoon dip"
        case .eveningPeak: "Evening peak"
        case .windDown: "Wind-down"
        }
    }
}

struct WidgetKicker: View {
    let title: LocalizedStringKey
    let color: Color

    init(_ title: LocalizedStringKey, color: Color) {
        self.title = title
        self.color = color
    }

    var body: some View {
        Text(title)
            .font(.caption2.weight(.semibold))
            .tracking(0.65)
            .textCase(.uppercase)
            .foregroundStyle(color)
            .lineLimit(1)
            .minimumScaleFactor(0.55)
    }
}

private extension View {
    @ViewBuilder
    func widgetDebtLink(_ url: URL) -> some View {
        #if os(iOS)
        Link(destination: url) { self }
            .buttonStyle(.plain)
        #else
        self
        #endif
    }
}

private struct WidgetDebtRing: View {
    let progress: CGFloat
    let colors: WidgetColors

    var body: some View {
        GeometryReader { geometry in
            let diameter = min(geometry.size.width, geometry.size.height)
            let width = max(2, diameter * 0.062)
            let inset = diameter * 0.090
            ZStack {
                Circle()
                    .strokeBorder(colors.sky.opacity(0.43), style: StrokeStyle(lineWidth: 1, dash: [1, 4]))
                Circle()
                    .strokeBorder(colors.sky.opacity(0.20), lineWidth: width)
                    .padding(inset)
                if progress > 0 {
                    Circle()
                        .trim(from: 0, to: progress)
                        .stroke(
                            AngularGradient(colors: [colors.lavender, colors.sky, colors.mint, colors.lavender], center: .center),
                            style: StrokeStyle(lineWidth: width, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                        .padding(inset + width / 2)
                        .widgetAccentable()
                }
            }
        }
        .accessibilityHidden(true)
    }
}
