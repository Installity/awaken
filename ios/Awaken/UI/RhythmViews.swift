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
    let wake: Int
    let need: Int
    let isEstimate: Bool

    var body: some View {
        AwakenPage {
            AwakenHeading(
                kicker: "Daily rhythm",
                title: "Energy schedule",
                detail: "Find time for focus, lighter work, and a slower finish."
            )
            let rhythm = Rhythm(wake: wake, need: need, isEstimate: isEstimate)
            TimelineView(.everyMinute) { context in
                let elapsed = rhythm.elapsed(at: context.date)
                VStack(alignment: .leading, spacing: 17) {
                    RhythmChartCard(rhythm: rhythm, elapsed: elapsed, overview: false)

                    Text("Your windows")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(NightPalette.ink)
                        .accessibilityAddTraits(.isHeader)

                    VStack(spacing: 9) {
                        ForEach(rhythm.windows) { window in
                            windowCard(window, rhythm: rhythm, elapsed: elapsed)
                        }
                    }
                }
            }
        }
    }

    private func windowCard(_ window: RhythmWindow, rhythm: Rhythm, elapsed: Int) -> some View {
        HStack(alignment: .top, spacing: 10) {
            AwakenTile(icon: window.icon, tint: window.tint)
            VStack(alignment: .leading, spacing: 4) {
                Text(window.title).font(.subheadline.weight(.semibold)).foregroundStyle(NightPalette.ink)
                Text(rhythm.timeRange(for: window))
                    .font(.footnote.monospacedDigit().weight(.semibold))
                    .foregroundStyle(window.tint)
                if window.isActive(at: elapsed) {
                    Label("Active now", systemImage: "circle.fill")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(NightPalette.mint)
                }
                Text(window.hint)
                    .font(.footnote)
                    .foregroundStyle(NightPalette.quiet)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .awakenCard()
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("rhythm-\(window.id.rawValue)")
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
