import AwakenCore
import SwiftUI
import WidgetKit

struct AwakenWidgetContent: View {
    let family: WidgetFamily
    let content: WidgetLayoutContent

    @Environment(\.widgetRenderingMode) private var renderingMode
    @Environment(\.showsWidgetContainerBackground) private var showsBackground

    private static let homeURL = URL(string: "awaken://home")!
    private static let scheduleURL = URL(string: "awaken://schedule")!

    private var colors: WidgetColors {
        WidgetColors(usesBackdrop: renderingMode == .fullColor && showsBackground)
    }

    var body: some View {
        switch family {
        case .systemMedium:
            medium.widgetURL(Self.scheduleURL)
        case .systemLarge:
            large.widgetURL(Self.scheduleURL)
        default:
            small.widgetURL(Self.homeURL)
        }
    }

    private var small: some View {
        VStack(spacing: 3) {
            WidgetKicker("Sleep debt", color: colors.sky)
            GeometryReader { geometry in
                let diameter = max(0, min(geometry.size.width, geometry.size.height))
                Group {
                    if diameter < 60 {
                        let compactDiameter = min(diameter, geometry.size.width * 0.28)
                        HStack(spacing: 5) {
                            WidgetDebtRing(progress: debtProgress, colors: colors)
                                .frame(width: compactDiameter, height: compactDiameter)
                            debtAmount(.title2)
                        }
                    } else {
                        ZStack {
                            WidgetDebtRing(progress: debtProgress, colors: colors)
                                .frame(width: diameter, height: diameter)
                            debtAmount(.title2)
                                .frame(maxWidth: diameter * 0.74)
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            Text(debtStatus)
                .font(.caption.weight(.semibold))
                .foregroundStyle(debtTint)
                .lineLimit(1)
                .minimumScaleFactor(0.55)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Sleep debt")
        .accessibilityValue(debtDescription)
    }

    private var medium: some View {
        VStack(spacing: 6) {
            HStack(spacing: 10) {
                GeometryReader { geometry in
                    VStack(alignment: .leading, spacing: 3) {
                        WidgetKicker("Sleep debt", color: colors.sky)
                        debtAmount(.title3)
                        Text(debtStatus)
                            .font(.caption2.weight(.semibold))
                            .foregroundStyle(debtTint)
                            .lineLimit(1)
                            .minimumScaleFactor(0.55)
                        WidgetDebtTrack(progress: debtProgress, colors: colors)
                            .frame(height: 3)
                            .frame(maxWidth: min(geometry.size.width, 65))
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                }
                .frame(idealWidth: 76, maxWidth: 86)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Sleep debt")
                .accessibilityValue(debtDescription)
                .widgetDebtLink(Self.homeURL)

                Rectangle().fill(colors.line).frame(width: 1).accessibilityHidden(true)
                VStack(spacing: 4) {
                    if content.wakeMinutes == nil {
                        Text("Log a night to see your rhythm")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(colors.quiet)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .lineLimit(2)
                            .minimumScaleFactor(0.65)
                    } else {
                        mediumWindow("Now", window: content.current)
                        mediumWindow("Next", window: content.next.first)
                        if let countdown {
                            countdownView(countdown)
                        }
                    }
                }
                .frame(maxWidth: .infinity)
            }
            .frame(maxHeight: .infinity)

            rule

            HStack(spacing: 10) {
                timeItem("Caffeine cutoff", icon: "cup.and.saucer", date: content.caffeineCutoff, tint: colors.amber)
                Spacer(minLength: 0)
                timeItem("Bedtime", icon: "moon", date: content.bedtime, tint: colors.lavender)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var large: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .center, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    WidgetKicker("Daily rhythm", color: colors.sky)
                    Text("Energy outlook")
                        .font(.system(.title2, design: .rounded, weight: .bold))
                        .foregroundStyle(colors.ink)
                        .lineLimit(1)
                        .minimumScaleFactor(0.55)
                        .accessibilityAddTraits(.isHeader)
                }
                Spacer(minLength: 0)
                HStack(spacing: 6) {
                    WidgetDebtRing(progress: debtProgress, colors: colors)
                        .frame(width: 25, height: 25)
                    VStack(alignment: .leading, spacing: 1) {
                        WidgetKicker("Sleep debt", color: colors.sky)
                        debtAmount(.subheadline)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Sleep debt")
                .accessibilityValue(debtDescription)
                .widgetDebtLink(Self.homeURL)
            }

            if let wake = content.wakeMinutes, let elapsed = content.elapsedMinutes {
                WidgetEnergyPlot(
                    wake: wake, elapsed: elapsed, current: content.current, upcoming: content.next, colors: colors
                )
                .frame(maxHeight: .infinity)
            } else {
                VStack(spacing: 5) {
                    Image(systemName: "moon.stars")
                        .font(.title2)
                        .foregroundStyle(colors.lavender)
                        .accessibilityHidden(true)
                    Text("No energy outlook yet")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(colors.ink)
                    Text("Log a night to see your rhythm")
                        .font(.caption)
                        .foregroundStyle(colors.quiet)
                }
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.55)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            rule
            WidgetKicker("Coming up", color: colors.sky)
                .accessibilityAddTraits(.isHeader)
            if content.next.isEmpty {
                Text("No upcoming windows")
                    .font(.caption)
                    .foregroundStyle(colors.quiet)
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
            } else {
                VStack(spacing: 5) {
                    ForEach(Array(content.next.prefix(2).enumerated()), id: \.offset) { _, window in
                        upcomingRow(window)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var debtProgress: CGFloat {
        min(1, max(0, CGFloat(content.debtMinutes ?? 0) / CGFloat(max(1, content.goalMinutes))))
    }

    private var debtTint: Color {
        if let debt = content.debtMinutes { return debt == 0 ? colors.mint : colors.lavender }
        return colors.quiet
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

    private var rule: some View {
        Rectangle().fill(colors.line).frame(height: 1).accessibilityHidden(true)
    }

    private func mediumWindow(_ title: LocalizedStringKey, window: WidgetLayoutWindow?) -> some View {
        HStack(alignment: .top, spacing: 5) {
            WidgetKicker(title, color: colors.sky)
                .frame(idealWidth: 31, maxWidth: 34, alignment: .leading)
                .padding(.top, 1)
            if let window {
                VStack(alignment: .leading, spacing: 0) {
                    Text(window.kind.title)
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(colors.ink)
                    windowRange(window)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Text("No window")
                    .font(.caption)
                    .foregroundStyle(colors.quiet)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.55)
        .accessibilityElement(children: .combine)
    }

    private struct Countdown {
        let title: LocalizedStringKey
        let target: Date
    }

    private var countdown: Countdown? {
        if let active = content.current, active.end > content.date {
            return Countdown(title: "Ends in", target: active.end)
        }
        if let next = content.next.first, next.start > content.date {
            return Countdown(title: "Starts in", target: next.start)
        }
        return nil
    }

    private func countdownView(_ countdown: Countdown) -> some View {
        HStack(spacing: 4) {
            Image(systemName: "timer")
                .accessibilityHidden(true)
            Text(countdown.title)
            countdownTime(countdown).monospacedDigit()
        }
        .font(.caption2.weight(.semibold))
        .foregroundStyle(colors.mint)
        .lineLimit(1)
        .minimumScaleFactor(0.55)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func countdownTime(_ countdown: Countdown) -> Text {
        #if os(iOS)
        Text(timerInterval: content.date...countdown.target, countsDown: true)
        #else
        // ImageRenderer captures the entry's remaining time rather than the Mac's live clock.
        let remaining = Int(countdown.target.timeIntervalSince(content.date))
        return Text(Duration.seconds(remaining).formatted(.time(pattern: .hourMinuteSecond)))
        #endif
    }

    private func timeItem(
        _ title: LocalizedStringKey, icon: String, date: Date?, tint: Color
    ) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .foregroundStyle(tint)
                .widgetAccentable()
                .accessibilityHidden(true)
            Text(title).foregroundStyle(colors.quiet)
            Text(date.map(WidgetLayoutWindow.clock) ?? "—")
                .monospacedDigit()
                .foregroundStyle(colors.ink)
                .accessibilityLabel(date.map { Text($0, format: .dateTime.hour().minute()) } ?? Text("Not available"))
        }
        .font(.caption2.weight(.medium))
        .lineLimit(1)
        .minimumScaleFactor(0.55)
        .accessibilityElement(children: .combine)
    }

    private func windowRange(_ window: WidgetLayoutWindow) -> some View {
        let clock = Date.FormatStyle.dateTime.hour().minute()
        return Text(window.range)
            .font(.caption2.monospacedDigit())
            .foregroundStyle(colors.tint(window.kind))
            .accessibilityLabel(Text("From \(window.start, format: clock) to \(window.end, format: clock)"))
    }

    private func upcomingRow(_ window: WidgetLayoutWindow) -> some View {
        HStack(spacing: 7) {
            Image(systemName: window.kind.icon)
                .font(.caption.weight(.semibold))
                .foregroundStyle(colors.tint(window.kind))
                .widgetAccentable()
                .frame(width: 20)
                .accessibilityHidden(true)
            Text(window.kind.title)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(colors.ink)
            Spacer(minLength: 4)
            windowRange(window)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.55)
        .accessibilityElement(children: .combine)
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

    fileprivate var icon: String {
        switch self {
        case .grogginess: "sun.horizon"
        case .morningLight: "sun.max"
        case .morningPeak: "sparkles"
        case .afternoonDip: "waveform.path"
        case .eveningPeak: "bolt"
        case .windDown: "moon"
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

private struct WidgetDebtTrack: View {
    let progress: CGFloat
    let colors: WidgetColors

    var body: some View {
        GeometryReader { geometry in
            ZStack(alignment: .leading) {
                Capsule().fill(colors.line)
                if progress > 0 {
                    Capsule()
                        .fill(LinearGradient(colors: [colors.lavender, colors.sky], startPoint: .leading, endPoint: .trailing))
                        .frame(width: geometry.size.width * progress)
                        .widgetAccentable()
                }
            }
        }
        .accessibilityHidden(true)
    }
}
