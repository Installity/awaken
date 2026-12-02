import AwakenCore
import SwiftUI

struct EnergyClock {
    let locale: Locale

    func time(_ minute: Int) -> String {
        date(minute).formatted(style.hour().minute())
    }

    func hour(_ minute: Int) -> String {
        date(minute).formatted(style.hour(.defaultDigits(amPM: .narrow)))
    }

    func range(for window: EnergyCurve.Window, on curve: EnergyCurve, separator: String = " to ") -> String {
        let start = time(curve.minute(of: window.startOffset))
        guard window.endOffset != window.startOffset else { return start }
        return "\(start)\(separator)\(time(curve.minute(of: window.endOffset)))"
    }

    func windowDescription(for reading: EnergyCurve.Reading, on curve: EnergyCurve) -> String {
        guard let window = reading.window else { return "Between windows" }
        return "\(window.id.title), \(range(for: window, on: curve))"
    }

    private var style: Date.FormatStyle {
        Date.FormatStyle(locale: locale, timeZone: .gmt)
    }

    private func date(_ minute: Int) -> Date {
        Date(timeIntervalSince1970: TimeInterval(SleepMath.wrapTime(minute) * 60))
    }
}

extension EnergyCurve.Kind {
    var title: String {
        switch self {
        case .grogginess: "Grogginess"
        case .morningLight: "Morning light"
        case .morningPeak: "Morning peak"
        case .afternoonDip: "Afternoon dip"
        case .caffeineCutoff: "Last caffeine"
        case .eveningPeak: "Evening peak"
        case .windDown: "Wind-down"
        case .melatonin: "Melatonin window"
        case .overnight: "Sleep window"
        }
    }

    var callout: String {
        switch self {
        case .morningPeak, .eveningPeak: "Peak"
        case .afternoonDip: "Dip"
        default: title
        }
    }

    var isHighlight: Bool {
        switch self {
        case .morningPeak, .afternoonDip, .eveningPeak: true
        default: false
        }
    }

    var tint: Color {
        switch self {
        case .grogginess, .windDown, .melatonin, .overnight: NightPalette.lavender
        case .morningLight, .caffeineCutoff: NightPalette.amber
        case .morningPeak: NightPalette.sky
        case .afternoonDip: NightPalette.coral
        case .eveningPeak: NightPalette.mint
        }
    }

    var icon: String {
        switch self {
        case .grogginess: "sun.horizon"
        case .morningLight: "sun.max"
        case .morningPeak: "scope"
        case .afternoonDip: "waveform.path"
        case .caffeineCutoff: "cup.and.saucer"
        case .eveningPeak: "bolt"
        case .windDown: "moon.haze"
        case .melatonin, .overnight: "moon.stars"
        }
    }

    var tip: String {
        switch self {
        case .grogginess:
            "Start with something easy. Give yourself time to get moving before making big decisions or tackling demanding work."
        case .morningLight:
            "Step outside when you can. Even a short walk in daylight can help signal that your day has begun."
        case .morningPeak:
            "Keep this stretch for one task that needs your full attention. Try closing the inbox and silencing notifications until you reach a stopping point."
        case .afternoonDip:
            "Leave room for a walk or lighter work. If you nap, keep it short and early enough that it doesn't get in the way of bedtime."
        case .caffeineCutoff:
            "If you have caffeine today, try making this your last cup. Switch to decaf or a caffeine-free drink afterward if caffeine tends to keep you up."
        case .eveningPeak:
            "Use this second lift for a creative project, errands, or movement you enjoy. You don't have to fill the whole window."
        case .windDown:
            "Dim the lights and pick one quiet cue to end the day: a shower, reading, or jotting down tomorrow's first task."
        case .melatonin:
            "An estimated time to settle into sleep, based on your usual wake time and sleep need."
        case .overnight:
            "This is the sleep opportunity that matches your wake time and sleep goal. Give yourself a dark, quiet space and a little time to settle."
        }
    }
}

struct EnergyScrubCard: View {
    let reading: EnergyCurve.Reading
    let curve: EnergyCurve
    let clock: EnergyClock

    var body: some View {
        let tint = reading.window?.id.tint ?? NightPalette.sky
        VStack(alignment: .leading, spacing: 5) {
            Text(clock.time(reading.minute))
                .font(.title3.monospacedDigit().bold())
                .foregroundStyle(tint)
            if let window = reading.window {
                Text("\(window.id.title) · \(clock.range(for: window, on: curve, separator: "–"))")
                    .font(.subheadline.weight(.semibold))
            } else {
                Text("Between windows")
                    .font(.subheadline.weight(.semibold))
            }
            Text("Energy estimate: \(reading.level, format: .percent.precision(.fractionLength(0)))")
                .font(.footnote)
                .foregroundStyle(NightPalette.quiet)
            if reading.isPastCaffeineCutoff {
                Label("Past last caffeine", systemImage: "cup.and.saucer")
                    .font(.footnote)
                    .foregroundStyle(NightPalette.amber)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(NightPalette.raised, in: RoundedRectangle(cornerRadius: 16))
        .overlay {
            RoundedRectangle(cornerRadius: 16).strokeBorder(tint.opacity(0.55), lineWidth: 1)
        }
        .shadow(color: NightPalette.canvas.opacity(0.65), radius: 12, y: 5)
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("energy-scrub-card")
    }
}

struct EnergyWindowSheet: View {
    let window: EnergyCurve.Window
    let curve: EnergyCurve
    let clock: EnergyClock
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        AwakenPage {
            HStack {
                AwakenTile(icon: window.id.icon, tint: window.id.tint)
                Spacer()
                Button("Done") { dismiss() }
                    .font(.body.weight(.semibold))
                    .frame(minHeight: 44)
            }
            AwakenHeading(kicker: "Energy window", title: window.id.title, detail: window.id.tip)
                .accessibilityIdentifier("energy-window-tip")
            Text(clock.range(for: window, on: curve))
                .font(.subheadline.monospacedDigit().weight(.semibold))
                .foregroundStyle(window.id.tint)
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}
