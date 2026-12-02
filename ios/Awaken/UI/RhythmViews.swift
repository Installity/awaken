import AwakenCore
import SwiftUI

struct HomeView: View {
    let model: AppModel
    let openJournal: () -> Void
    let openSchedule: () -> Void

    var body: some View {
        AwakenPage {
            AwakenHeading(
                kicker: "Awaken / Daily overview",
                title: "Sleep, in focus.",
                detail: "See how your nights add up and find your rhythm for today."
            )
            let nights = model.nights
            DebtGauge(debt: model.debtMinutes, goal: model.sleepNeedMinutes, count: min(nights.count, SleepMath.debtNights))

            if nights.isEmpty {
                Button(action: openJournal) {
                    Label("Open sleep log", systemImage: "pencil.line")
                }
                .buttonStyle(AwakenActionStyle(prominent: false))
            }

            let rhythm = Rhythm(
                wake: model.scheduleWakeMinutes, need: model.sleepNeedMinutes, isEstimate: nights.isEmpty
            )
            TimelineView(.everyMinute) { context in
                let elapsed = rhythm.elapsed(at: context.date)
                VStack(spacing: 18) {
                    RhythmChartCard(rhythm: rhythm, elapsed: elapsed, overview: true)
                    if let next = rhythm.nextPhase(after: elapsed) {
                        nextCard(next, rhythm: rhythm)
                    }
                }
            }
        }
    }

    private func nextCard(_ next: RhythmWindow, rhythm: Rhythm) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            AwakenCardHeading(title: next.title, kicker: "Next window", icon: next.icon, tint: next.tint)
            Text(rhythm.timeRange(for: next))
                .font(.subheadline.monospacedDigit().weight(.semibold))
                .foregroundStyle(next.tint)
            Text(next.hint).font(.subheadline).foregroundStyle(NightPalette.quiet)
            Divider().overlay(NightPalette.line)
            Button(action: openSchedule) {
                HStack {
                    Text("View full schedule")
                    Spacer()
                    Image(systemName: "arrow.right").accessibilityHidden(true)
                }
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(NightPalette.sky)
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .awakenCard()
    }
}

struct ScheduleView: View {
    let isEstimate: Bool
    private let curve: EnergyCurve
    private let points: [EnergyCurve.Point]

    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var day = Day.today
    @State private var selectedWindow: EnergyCurve.Window?
    @State private var touchMinute: Int?
    @State private var accessibilityMinute: Int?
    @State private var lastExploredMinute: Int?
    @AccessibilityFocusState private var explorerFocused: Bool

    init(wake: Int, need: Int, isEstimate: Bool) {
        self.isEstimate = isEstimate
        let curve = EnergyCurve(schedule: EnergySchedule(wakeMinutes: wake, needMinutes: need))
        self.curve = curve
        points = curve.samples()
    }

    private enum ScrubBand: Equatable {
        case inactive
        case active(EnergyCurve.Kind?)

        init(_ reading: EnergyCurve.Reading?) {
            self = reading.map { .active($0.window?.id) } ?? .inactive
        }
    }

    private enum Day: Hashable {
        case today, tomorrow
    }

    var body: some View {
        Group {
            if isEstimate {
                AwakenPage {
                    AwakenHeading(kicker: "Daily rhythm", title: "Energy",
                                  detail: "Find the focus and slower moments in your day.")
                    ContentUnavailableView(
                        "Your day starts with sleep", systemImage: "moon.stars",
                        description: Text("Add a night in Log or import sleep from Apple Health in Settings to see your energy timeline.")
                    )
                    .accessibilityIdentifier("energy-empty")
                    .awakenCard()
                }
            } else {
                let clock = EnergyClock(locale: locale)
                TimelineView(.everyMinute) { context in
                    let minute = Self.minute(at: context.date)
                    let reading = (touchMinute ?? accessibilityMinute).map { curve.reading(at: $0) }
                    VStack(spacing: 0) {
                        header(clock: clock, minute: minute)
                        Divider().overlay(NightPalette.line)
                        ScrollViewReader { proxy in
                            ScrollView {
                                EnergyTimeline(
                                    curve: curve, points: points, clock: clock,
                                    now: day == .today ? minute : nil, reading: reading,
                                    accessibilityMinute: accessibilityMinute,
                                    select: { selectedWindow = $0 },
                                    scrub: { minute in
                                        touchMinute = minute
                                        if let minute { lastExploredMinute = minute }
                                    }
                                )
                                .frame(maxWidth: 560)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 10)
                                .frame(maxWidth: .infinity)
                            }
                            .accessibilityIdentifier("energy-scroll")
                            .overlay(alignment: .top) {
                                if let reading {
                                    EnergyScrubCard(reading: reading, curve: curve, clock: clock)
                                        .padding(.horizontal, 24)
                                        .padding(.top, 14)
                                        .allowsHitTesting(false)
                                        .accessibilityHidden(explorerFocused)
                                }
                            }
                            .task(id: accessibilityMinute) {
                                guard accessibilityMinute != nil else { return }
                                await Task.yield()
                                guard !Task.isCancelled else { return }
                                proxy.scrollTo(EnergyTimeline.ScrollTarget.exploration, anchor: .center)
                            }
                            .task(id: day) {
                                await Task.yield()
                                guard !Task.isCancelled else { return }
                                // Reposition only on entry or day changes, not on each clock tick.
                                if day == .today {
                                    proxy.scrollTo(EnergyTimeline.ScrollTarget.now, anchor: .center)
                                } else {
                                    proxy.scrollTo(EnergyTimeline.ScrollTarget.wake, anchor: .top)
                                }
                            }
                        }
                    }
                    .onChange(of: day) {
                        touchMinute = nil
                        accessibilityMinute = nil
                        lastExploredMinute = nil
                    }
                    .onChange(of: explorerFocused) {
                        if !explorerFocused { accessibilityMinute = nil }
                    }
                    .sensoryFeedback(.selection, trigger: ScrubBand(reading)) { previous, current in
                        if case .active = previous, case .active = current { return previous != current }
                        return false
                    }
                    .sheet(item: $selectedWindow) { window in
                        EnergyWindowSheet(window: window, curve: curve, clock: clock)
                    }
                }
                .background { NightSky() }
            }
        }
    }

    private func header(clock: EnergyClock, minute: Int) -> some View {
        VStack(alignment: .leading, spacing: 11) {
            if typeSize.isAccessibilitySize {
                title
                dayPicker
            } else {
                HStack {
                    title
                    Spacer(minLength: 8)
                    dayPicker.frame(width: 170)
                }
            }

            if day == .today {
                let current = curve.currentWindow(at: minute)
                let next = curve.nextWindow(after: minute)
                VStack(alignment: .leading, spacing: 4) {
                    if let current {
                        Text("\(current.id.title) until \(clock.time(curve.minute(of: current.endOffset)))")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(current.id.tint)
                    } else {
                        Text("Between energy windows")
                            .font(.subheadline.weight(.semibold))
                    }
                    Text("Next: \(next.id.title) at \(clock.time(curve.minute(of: next.startOffset)))")
                        .font(.footnote)
                        .foregroundStyle(NightPalette.quiet)
                }
                .accessibilityElement(children: .combine)
            } else {
                Text("Forecast based on waking at \(clock.time(curve.schedule.wakeMinutes)).")
                    .font(.subheadline)
                    .foregroundStyle(NightPalette.quiet)
            }
            explorer(clock: clock, minute: day == .today ? minute : curve.schedule.wakeMinutes)
        }
        .frame(maxWidth: 532, alignment: .leading)
        .padding(.horizontal, 18)
        .padding(.top, 12)
        .padding(.bottom, 13)
        .frame(maxWidth: .infinity)
        .background(NightPalette.canvas.opacity(0.75))
    }

    private func explorer(clock: EnergyClock, minute: Int) -> some View {
        let reading = curve.reading(at: lastExploredMinute ?? minute)
        return Label("Touch and hold, then drag to explore", systemImage: "hand.point.up.left")
            .font(.caption)
            .foregroundStyle(NightPalette.quiet)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Explore the energy timeline")
            .accessibilityValue("\(clock.time(reading.minute)), \(clock.windowDescription(for: reading, on: curve))")
            .accessibilityHint("Swipe up or down to move by 30 minutes.")
            .accessibilityIdentifier("energy-explorer")
            .accessibilityFocused($explorerFocused)
            .accessibilityAdjustableAction { direction in
                let offset: Int
                switch direction {
                case .increment: offset = 30
                case .decrement: offset = -30
                @unknown default: return
                }
                let selected = SleepMath.wrapTime(reading.minute + offset)
                accessibilityMinute = selected
                lastExploredMinute = selected
            }
    }

    private var title: some View {
        VStack(alignment: .leading, spacing: 2) {
            AwakenKicker(text: "Daily rhythm")
            Text("Energy")
                .font(.largeTitle.bold())
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("energy-chart")
        }
    }

    private var dayPicker: some View {
        Picker("Forecast day", selection: $day) {
            Text("Today").tag(Day.today)
            Text("Tomorrow").tag(Day.tomorrow)
        }
        .pickerStyle(.segmented)
    }

    private static func minute(at date: Date) -> Int {
        #if DEBUG && targetEnvironment(simulator)
        let arguments = ProcessInfo.processInfo.arguments
        if arguments.contains("--ui-testing"),
           let index = arguments.firstIndex(of: "--energy-test-minute"),
           let value = arguments.dropFirst(index + 1).first.flatMap(Int.init) {
            return SleepMath.wrapTime(value)
        }
        #endif
        return SleepMath.minutesSinceMidnight(date)
    }
}

private struct RhythmChartCard: View {
    let rhythm: Rhythm
    let elapsed: Int
    let overview: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            AwakenCardHeading(
                title: overview ? "Energy at a glance" : "Your 24-hour outlook",
                kicker: "From wake to wake", icon: "waveform.path", tint: NightPalette.sky
            )
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) { wakeTag; bedtimeTag }
                VStack(alignment: .leading, spacing: 6) { wakeTag; bedtimeTag }
            }
            EnergyChart(windows: rhythm.windows, wake: rhythm.wake, elapsed: elapsed)
            if !overview {
                Text(rhythm.isEstimate
                     ? "No wake time logged yet. This estimate starts at 07:00."
                     : "This estimate uses your most recent logged wake time, not a measurement of your energy.")
                    .font(.footnote)
                    .foregroundStyle(NightPalette.quiet)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .awakenCard()
    }

    private var wakeTag: some View {
        tag(
            rhythm.isEstimate
                ? "\(SleepMath.formatTime(rhythm.wake)) default wake"
                : "\(SleepMath.formatTime(rhythm.wake)) logged wake",
            icon: "sunrise"
        )
    }

    private var bedtimeTag: some View {
        tag("\(SleepMath.formatTime(rhythm.bedtime)) bedtime goal", icon: "moon")
    }

    private func tag(_ text: String, icon: String) -> some View {
        Label(text, systemImage: icon)
            .font(.caption.monospacedDigit())
            .foregroundStyle(NightPalette.sky)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(NightPalette.canvas.opacity(0.65), in: Capsule())
            .overlay { Capsule().strokeBorder(NightPalette.line, lineWidth: 1) }
    }
}

private struct Rhythm {
    let wake: Int
    let bedtime: Int
    let isEstimate: Bool
    let windows: [RhythmWindow]

    init(wake: Int, need: Int, isEstimate: Bool) {
        let schedule = EnergySchedule(wakeMinutes: wake, needMinutes: need)
        let offsets = schedule.offsets
        self.wake = schedule.wakeMinutes
        self.bedtime = schedule.bedtime
        self.isEstimate = isEstimate

        func window(
            _ id: RhythmWindow.Kind, _ title: String, _ icon: String, _ tint: Color,
            _ hint: String, _ range: EnergySchedule.Window
        ) -> RhythmWindow {
            RhythmWindow(
                id: id, title: title, icon: icon, tint: tint, hint: hint,
                start: range.startMinute, end: range.endMinute
            )
        }

        windows = [
            window(.grogginess, "Grogginess", "sun.horizon", NightPalette.lavender,
                   "Give yourself time to get going.", offsets.grogginess),
            window(.morningLight, "Morning light", "sun.max", NightPalette.amber,
                   "Step outside or find a bright spot soon after waking.", offsets.morningLight),
            window(.morningPeak, "Morning peak", "sparkles", NightPalette.sky,
                   "Make time for work that needs your full attention.", offsets.morningPeak),
            window(.afternoonDip, "Afternoon dip", "waveform.path", NightPalette.coral,
                   "Take a short break or switch to a lighter task.", offsets.afternoonDip),
            RhythmWindow(id: .caffeineCutoff, title: "Caffeine cutoff", icon: "cup.and.saucer", tint: NightPalette.amber,
                         hint: "Consider switching to decaf from here.", start: offsets.caffeineCutoff, end: nil),
            window(.eveningPeak, "Evening peak", "bolt", NightPalette.mint,
                   "Use this second lift for movement or creative work.", offsets.eveningPeak),
            window(.windDown, "Wind-down", "moon", NightPalette.lavender,
                   "Dim the lights and make space for rest.", offsets.windDown)
        ].sorted { $0.start < $1.start }
    }

    func elapsed(at date: Date) -> Int {
        SleepMath.wrapTime(SleepMath.minutesSinceMidnight(date) - wake)
    }

    func nextPhase(after elapsed: Int) -> RhythmWindow? {
        let phases = windows.filter { $0.id != .morningLight && $0.end != nil }
        return phases.first { $0.start > elapsed } ?? phases.first
    }

    func timeRange(for window: RhythmWindow) -> String {
        let start = SleepMath.formatTime(wake + window.start)
        guard let end = window.end else { return start }
        return "\(start) – \(SleepMath.formatTime(wake + end))"
    }
}
