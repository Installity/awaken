import AwakenCore
import SwiftUI

struct SleepHomeView: View {
    let model: AppModel
    let openLog: () -> Void
    let openEnergy: () -> Void
    let openSettings: () -> Void

    @Environment(\.calendar) private var calendar
    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let nights = model.nights.map(\.night)
        let metrics = model.homeMetrics
        let schedule = EnergySchedule(wakeMinutes: model.scheduleWakeMinutes, needMinutes: model.sleepNeedMinutes)

        AwakenPage {
            TimelineView(.everyMinute) { context in
                VStack(alignment: .leading, spacing: 16) {
                    header(endingAt: metrics.debtWindow?.upperBound ?? context.date)
                    SleepDebtHero(
                        debt: metrics.debtMinutes, nightCount: metrics.nightsInDebtWindow, isCalibrated: metrics.isDebtCalibrated
                    )
                    summary(metrics, hasNights: !nights.isEmpty)
                    nextUp(schedule, now: context.date)
                    if nights.isEmpty {
                        Button(action: openLog) {
                            Label("Log a night to get started", systemImage: "pencil.line")
                        }
                        .buttonStyle(AwakenActionStyle(prominent: false))
                    }
                }
            }
        }
    }

    private func header(endingAt date: Date) -> some View {
        let range = HomeMetrics.dateRange(endingAt: date, calendar: calendar)
        let format = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
            .month(.abbreviated).day()

        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 3) {
                Text("My sleep")
                    .font(.largeTitle.weight(.bold))
                    .accessibilityAddTraits(.isHeader)
                Text("\(range.lowerBound.formatted(format)) – \(range.upperBound.formatted(format))")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(NightPalette.quiet)
            }
            Spacer(minLength: 0)
            Button(action: openSettings) {
                Image(systemName: "person.crop.circle")
                    .font(.title2.weight(.medium))
                    .foregroundStyle(NightPalette.lavender)
                    .frame(minWidth: 48, minHeight: 48)
                    .background(NightPalette.raised.opacity(0.66), in: Circle())
                    .overlay { Circle().strokeBorder(NightPalette.line) }
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Open Settings")
            .accessibilityIdentifier("sleep-settings")
        }
    }

    private func summary(_ metrics: HomeMetrics, hasNights: Bool) -> some View {
        let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 10))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 10))
        return layout {
            deltaTile(metrics.debtDeltaMinutes, hasNights: hasNights)
            Button(action: openEnergy) {
                VStack(alignment: .leading, spacing: 7) {
                    HStack(spacing: 4) {
                        Text("Energy potential")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(NightPalette.quiet)
                        Spacer(minLength: 0)
                        chevron
                    }
                    Text(metrics.energyPotential.formatted(.percent.scale(1)))
                        .font(.title3.monospacedDigit().weight(.bold))
                        .foregroundStyle(NightPalette.mint)
                }
                .modifier(SleepSummaryTile())
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Energy potential")
            .accessibilityValue(metrics.energyPotential.formatted(.percent.scale(1)))
            .accessibilityHint("Opens the Energy tab")
            .accessibilityIdentifier("energy-potential")
        }
    }

    private func deltaTile(_ delta: Int, hasNights: Bool) -> some View {
        let tint = delta < 0 ? NightPalette.mint : delta > 0 ? NightPalette.amber : NightPalette.sky
        let sign = delta < 0 ? "−" : delta > 0 ? "+" : ""
        return VStack(alignment: .leading, spacing: 7) {
            Text("Since last night")
                .font(.caption.weight(.semibold))
                .foregroundStyle(NightPalette.quiet)
            Text(hasNights ? "\(sign)\(SleepMath.formatDuration(abs(delta))) debt" : "No nights logged")
                .font(.caption.monospacedDigit().weight(.semibold))
                .foregroundStyle(tint)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(tint.opacity(0.12), in: Capsule())
        }
        .modifier(SleepSummaryTile())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Since last night")
        .accessibilityValue(deltaDescription(delta, hasNights: hasNights))
    }

    private func deltaDescription(_ delta: Int, hasNights: Bool) -> String {
        if !hasNights { return "No nights logged" }
        if delta == 0 { return "No change in debt" }
        let duration = spokenSleepDuration(abs(delta), calendar: calendar)
        return delta < 0 ? "\(duration) less debt" : "\(duration) more debt"
    }

    private func nextUp(_ schedule: EnergySchedule, now: Date) -> some View {
        let minute = SleepMath.minutesSinceMidnight(now, calendar: calendar)
        let items = HomeMetrics.nextUp(in: schedule, at: minute)

        return VStack(alignment: .leading, spacing: 9) {
            Text("Next up")
                .font(.title3.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                ForEach(items) { item in
                    if item.id != items.first?.id {
                        Divider().overlay(NightPalette.line).padding(.leading, 54)
                    }
                    scheduleRow(item)
                }
            }
            .background(NightPalette.panel, in: RoundedRectangle(cornerRadius: 18))
            .overlay {
                RoundedRectangle(cornerRadius: 18).strokeBorder(NightPalette.line)
                    .allowsHitTesting(false)
            }
        }
    }

    private func scheduleRow(_ item: HomeMetrics.ScheduleItem) -> some View {
        let style = item.id.homeStyle
        let start = clockTime(item.startMinute)
        let end = item.endMinute.map(clockTime)

        return Button(action: openEnergy) {
            HStack(spacing: 10) {
                AwakenTile(icon: style.icon, tint: style.tint)
                VStack(alignment: .leading, spacing: 3) {
                    Text(style.title)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(NightPalette.ink)
                    Text(end.map { "\(start) – \($0)" } ?? start)
                        .font(.footnote.monospacedDigit())
                        .foregroundStyle(NightPalette.quiet)
                }
                Spacer(minLength: 0)
                chevron
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .frame(minHeight: 48)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(style.title)
        .accessibilityValue(end.map { "\(start) to \($0)" } ?? start)
        .accessibilityHint("Opens the Energy tab")
        .accessibilityIdentifier("next-up-\(item.id.rawValue)")
    }

    private var chevron: some View {
        Image(systemName: "chevron.right")
            .font(.caption2.weight(.semibold))
            .foregroundStyle(NightPalette.sky)
            .accessibilityHidden(true)
    }

    private func clockTime(_ minute: Int) -> String {
        let date = Date(timeIntervalSince1970: TimeInterval(minute * 60))
        let format = Date.FormatStyle(date: .omitted, time: .shortened, locale: locale, timeZone: .gmt)
        return date.formatted(format).lowercased(with: locale)
    }
}

private struct SleepSummaryTile: ViewModifier {
    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, minHeight: 48, alignment: .topLeading)
            .padding(12)
            .background(NightPalette.panel, in: RoundedRectangle(cornerRadius: 16))
            .overlay {
                RoundedRectangle(cornerRadius: 16).strokeBorder(NightPalette.line)
                    .allowsHitTesting(false)
            }
    }
}

private struct SleepDebtHero: View {
    let debt: Int
    let nightCount: Int
    let isCalibrated: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.calendar) private var calendar
    @ScaledMetric(relativeTo: .largeTitle) private var numberSize = 49.0
    @State private var appeared = false

    private var progress: CGFloat {
        guard appeared || reduceMotion else { return 0 }
        return min(1, CGFloat(debt) / CGFloat(HomeMetrics.debtGaugeCapMinutes))
    }

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: 26)
        ZStack {
            Color.clear.aspectRatio(1.25, contentMode: .fit)
            VStack(spacing: 0) {
                HStack {
                    AwakenKicker(text: "Sleep balance")
                    Spacer()
                }
                Spacer(minLength: 18)
                VStack(spacing: 3) {
                    Text(SleepMath.formatDuration(debt))
                        .font(.system(size: numberSize, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .multilineTextAlignment(.center)
                        .accessibilityLabel("Sleep debt")
                        .accessibilityValue(spokenSleepDuration(debt, calendar: calendar))
                        .accessibilityIdentifier("sleep-debt")
                    Text("Sleep debt")
                        .font(.headline.weight(.medium))
                        .foregroundStyle(NightPalette.quiet)
                        .accessibilityHidden(true)
                    if isCalibrated {
                        Text("Calibrated")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(NightPalette.mint)
                    }
                }
                .padding(.trailing, 26)
                Spacer(minLength: 18)
                Text(nightCount >= SleepMath.debtNights
                     ? "Last \(SleepMath.debtNights) nights"
                     : "\(nightCount) of \(SleepMath.debtNights) nights logged")
                    .font(.caption2.weight(.medium))
                    .foregroundStyle(NightPalette.quiet)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(19)
        }
        .background {
            ZStack {
                NightPalette.panel
                RadialGradient(
                    colors: [NightPalette.raised, NightPalette.panel, NightPalette.canvas],
                    center: UnitPoint(x: 0.22, y: 0.52), startRadius: 5, endRadius: 350
                )
                Canvas { context, size in
                    let center = SleepOrbit.center(in: CGRect(origin: .zero, size: size))
                    for scale in [0.34, 0.53, 0.81] {
                        let radius = size.width * scale
                        let orbit = CGRect(x: center.x - radius, y: center.y - radius, width: 2 * radius, height: 2 * radius)
                        context.stroke(Path(ellipseIn: orbit), with: .color(NightPalette.sky.opacity(0.14)))
                    }
                }
                SleepOrbit(progress: 1)
                    .stroke(NightPalette.lavender.opacity(0.19), style: StrokeStyle(lineWidth: 6, lineCap: .round))
                SleepOrbit(progress: progress)
                    .stroke(
                        LinearGradient(
                            stops: [
                                .init(color: NightPalette.lavender, location: 0),
                                .init(color: NightPalette.sky, location: 0.32),
                                .init(color: NightPalette.mint, location: 0.68)
                            ],
                            startPoint: .top, endPoint: .bottom
                        ),
                        style: StrokeStyle(lineWidth: 6, lineCap: .round)
                    )
                    .shadow(color: NightPalette.mint.opacity(0.55), radius: 9)
            }
            .accessibilityHidden(true)
        }
        .clipShape(shape)
        .overlay { shape.strokeBorder(NightPalette.line).allowsHitTesting(false) }
        .onAppear { appeared = true }
        .animation(reduceMotion ? nil : .easeOut(duration: 0.65), value: progress)
    }
}

private struct SleepOrbit: Shape {
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    static func center(in rect: CGRect) -> CGPoint {
        CGPoint(x: rect.minX + rect.width * 0.16, y: rect.midY)
    }

    func path(in rect: CGRect) -> Path {
        guard progress > 0 else { return Path() }
        var path = Path()
        path.addArc(
            center: Self.center(in: rect),
            radius: rect.width * 0.71,
            startAngle: .degrees(-32),
            endAngle: .degrees(-32 + 64 * Double(progress)),
            clockwise: false
        )
        return path
    }
}

private func spokenSleepDuration(_ minutes: Int, calendar: Calendar) -> String {
    let formatter = DateComponentsFormatter()
    formatter.calendar = calendar
    formatter.allowedUnits = [.hour, .minute]
    formatter.unitsStyle = .full
    formatter.zeroFormattingBehavior = .dropAll
    return formatter.string(from: TimeInterval(minutes) * 60) ?? SleepMath.formatDuration(minutes)
}

private extension HomeMetrics.ScheduleItem.Kind {
    var homeStyle: (title: String, icon: String, tint: Color) {
        switch self {
        case .morningLight: ("Morning light", "sun.max", NightPalette.amber)
        case .grogginess: ("Slow start", "sun.horizon", NightPalette.lavender)
        case .morningPeak: ("Morning peak", "sparkles", NightPalette.sky)
        case .afternoonDip: ("Afternoon dip", "waveform.path", NightPalette.coral)
        case .eveningPeak: ("Evening peak", "bolt", NightPalette.mint)
        case .caffeineCutoff: ("Caffeine cutoff", "cup.and.saucer", NightPalette.amber)
        case .windDown: ("Wind-down", "moon", NightPalette.lavender)
        case .melatonin: ("Melatonin window", "moon.stars", NightPalette.lavender)
        }
    }
}
