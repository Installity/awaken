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
            auroraHeadline()
            GeometryReader { geometry in
                let diameter = max(0, min(geometry.size.width, geometry.size.height))
                ZStack {
                    WidgetDebtRing(progress: debtProgress, colors: colors)
                    // Reserve an inscribed text box clear of the progress stroke.
                    debtText
                        .font(.system(size: max(1, min(22, diameter * 0.27)), weight: .bold))
                        .frame(width: diameter * 0.66, height: diameter * 0.33)
                }
                .frame(width: diameter, height: diameter)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            (content.debtMinutes == nil ? Text("Log a night") : Text("Sleep debt · \(Text(debtStatus))"))
                .widgetFont(.caption, points: 12, weight: .semibold)
                .foregroundStyle(colors.quiet)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
        #if os(macOS)
        .transformEnvironment(\.widgetPreviewTextScale) { $0 = min($0, 1.22) }
        #endif
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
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
            let height = geometry.size.height
            HStack(spacing: gap) {
                rhythmSummary(large: large)
                    .dynamicTypeSize(...(large ? .xxxLarge : .xxLarge))
                    .frame(width: width * 0.39, height: height)
                if let wake = content.wakeMinutes, let elapsed = content.elapsedMinutes {
                    WidgetEnergyPlot(
                        wake: wake, elapsed: elapsed, current: content.current,
                        colors: colors, compact: !large
                    )
                    .frame(width: width * 0.30, height: height)
                    ViewThatFits(in: .vertical) {
                        windowsPanel(large: large)
                            .fixedSize(horizontal: false, vertical: true)
                        windowsPanel(large: large, condensed: true)
                            .environment(\.widgetCondensedText, true)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .dynamicTypeSize(...(large ? .xxxLarge : .xxLarge))
                    #if os(macOS)
                    .transformEnvironment(\.widgetPreviewTextScale) { $0 = min($0, large ? 1.45 : 1.22) }
                    #endif
                    .frame(width: width * 0.31, height: height, alignment: .topLeading)
                } else {
                    Text("Log a night to see your rhythm")
                        .widgetFont(.subheadline, points: 15, weight: .semibold)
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
            auroraHeadline(compact: !large)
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
            if let bedtime = content.bedtime, let cutoff = content.caffeineCutoff, let wakeDate = content.nextWake {
                VStack(alignment: .leading, spacing: 1) {
                    WidgetKicker(isNight ? "Usual wake" : "Caffeine cutoff", color: colors.sky, lines: large ? 2 : 1)
                    Group {
                        if isNight {
                            clock(wakeDate)
                        } else {
                            clock(cutoff)
                        }
                    }
                    .widgetFont(.caption, points: 12, weight: .semibold)
                    .monospacedDigit()
                    .foregroundStyle(colors.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.5)
                }
                .accessibilityElement(children: .combine)

                let wakeIsNext = wakeDate < bedtime
                let next = wakeIsNext ? wakeDate : bedtime
                HStack(spacing: 4) {
                    Image(systemName: wakeIsNext ? "alarm.fill" : "bed.double.fill")
                        .accessibilityHidden(true)
                    clock(next)
                        .monospacedDigit()
                }
                .widgetFont(.caption2, points: 11, weight: .bold)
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
        #if os(macOS)
        .transformEnvironment(\.widgetPreviewTextScale) { $0 = min($0, large ? 1.45 : 1.22) }
        #endif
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
        case .melatonin: return "Ready for rest"
        case .grogginess, .morningLight: return "Ease into the day"
        case nil: return isNight ? "Night rhythm" : "Find your flow"
        }
    }

    private func auroraHeadline(compact: Bool = false) -> some View {
        Text(headline)
            .widgetFont(.subheadline, points: 15, weight: .bold, design: .rounded)
            .foregroundStyle(colors.ink)
            .lineLimit(compact ? 1 : 2)
            .minimumScaleFactor(0.5)
            .accessibilityAddTraits(.isHeader)
    }

    private func windowsPanel(large: Bool, condensed: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: large ? 10 : (condensed ? 2 : 4)) {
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
                    WidgetKicker("Caffeine cutoff", color: colors.amber, lines: 2)
                    clock(caffeine)
                        .widgetFont(.caption2, points: 11)
                        .monospacedDigit()
                        .foregroundStyle(colors.quiet)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                }
                .accessibilityElement(children: .combine)
            }
            VStack(alignment: .leading, spacing: 1) {
                WidgetKicker("Sleep debt", color: colors.quiet)
                debtText
                    .widgetFont(.caption, points: 12, weight: .bold)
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
                .widgetFont(.caption2, points: 11, weight: .semibold)
                .foregroundStyle(colors.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.50)
            let style = Date.FormatStyle.dateTime.hour().minute().locale(locale)
            let range = Calendar.current.isDate(window.start, inSameDayAs: window.end)
                ? (window.start..<window.end).formatted(.interval.hour().minute().locale(locale))
                : "\(window.start.formatted(style))–\(window.end.formatted(style))"
            Text(range)
                .widgetFont(.caption2, points: 11)
                .monospacedDigit()
                .foregroundStyle(colors.tint(window.kind))
                .lineLimit(1)
                .minimumScaleFactor(0.50)
        }
        .accessibilityElement(children: .combine)
    }

    private func clock(_ date: Date) -> Text {
        Text(date, format: .dateTime.hour().minute().locale(locale))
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

    private var debtText: some View {
        Text(content.debtMinutes.map(SleepMath.formatDuration) ?? "—")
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
        case .melatonin: "Melatonin window"
        }
    }
}

struct WidgetKicker: View {
    let title: LocalizedStringKey
    let color: Color
    let lines: Int

    init(_ title: LocalizedStringKey, color: Color, lines: Int = 1) {
        self.title = title
        self.color = color
        self.lines = lines
    }

    var body: some View {
        Text(title)
            .widgetFont(.caption2, points: 11, weight: .semibold)
            .tracking(0.65)
            .textCase(.uppercase)
            .foregroundStyle(color)
            .lineLimit(lines)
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

private struct WidgetCondensedText: EnvironmentKey {
    static let defaultValue = false
}

private extension EnvironmentValues {
    var widgetCondensedText: Bool {
        get { self[WidgetCondensedText.self] }
        set { self[WidgetCondensedText.self] = newValue }
    }
}

#if os(macOS)
// macOS ImageRenderer doesn't scale semantic fonts with Dynamic Type.
private struct WidgetPreviewTextScale: EnvironmentKey {
    static let defaultValue: CGFloat = 1
}

extension EnvironmentValues {
    var widgetPreviewTextScale: CGFloat {
        get { self[WidgetPreviewTextScale.self] }
        set { self[WidgetPreviewTextScale.self] = newValue }
    }
}

#endif

private struct WidgetFont: ViewModifier {
    @Environment(\.widgetCondensedText) private var condensed
    #if os(macOS)
    @Environment(\.widgetPreviewTextScale) private var previewScale
    #endif
    let style: Font.TextStyle
    let points: CGFloat
    let weight: Font.Weight
    let design: Font.Design

    func body(content: Content) -> some View {
        content.font(font)
    }

    private var font: Font {
        if condensed {
            return .system(size: points * 0.86, weight: weight, design: design)
        }
        #if os(macOS)
        return .system(size: points * previewScale, weight: weight, design: design)
        #else
        return .system(style, design: design, weight: weight)
        #endif
    }
}

private extension View {
    func widgetFont(
        _ style: Font.TextStyle, points: CGFloat, weight: Font.Weight = .regular, design: Font.Design = .default
    ) -> some View {
        modifier(WidgetFont(style: style, points: points, weight: weight, design: design))
    }
}
