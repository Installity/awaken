import AwakenCore
import SwiftUI

struct DebtGauge: View {
    let debt: Int
    let goal: Int
    let count: Int

    @Environment(\.dynamicTypeSize) private var typeSize

    private var progress: CGFloat { min(CGFloat(debt) / CGFloat(max(1, goal)), 1) }

    private var status: String {
        if count == 0 { return "No nights logged yet" }
        return debt == 0 ? "Your sleep is balanced" : "Sleep to catch up on"
    }

    private var readout: some View {
        VStack(spacing: 3) {
            Text(SleepMath.formatDuration(debt))
                .font(.system(.largeTitle, design: .rounded, weight: .bold))
                .monospacedDigit()
                .foregroundStyle(NightPalette.ink)
                .lineLimit(1)
                .minimumScaleFactor(0.80)
                .accessibilityLabel("Sleep debt")
                .accessibilityValue(SleepMath.formatDuration(debt))
                .accessibilityIdentifier("sleep-debt")
            Text(status)
                .font(.caption)
                .foregroundStyle(NightPalette.quiet)
        }
        .multilineTextAlignment(.center)
    }

    private var ring: some View {
        ZStack {
            Circle()
                .strokeBorder(NightPalette.sky.opacity(0.36), style: StrokeStyle(lineWidth: 1, dash: [1, 5]))
            Circle()
                .strokeBorder(NightPalette.sky.opacity(0.18), lineWidth: 9)
                .padding(12)
            Circle()
                .trim(from: 0, to: progress)
                .stroke(
                    AngularGradient(
                        colors: [NightPalette.lavender, NightPalette.sky, NightPalette.mint, NightPalette.lavender],
                        center: .center
                    ),
                    style: StrokeStyle(lineWidth: 9, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .padding(16.5)
            Circle()
                .strokeBorder(NightPalette.sky.opacity(0.20), lineWidth: 1)
                .padding(29)
            VStack {
                Circle()
                    .fill(NightPalette.sky)
                    .frame(width: 6, height: 6)
                    .padding(.top, 13.5)
                Spacer(minLength: 0)
            }
        }
        .frame(width: 188, height: 188)
        .accessibilityHidden(true)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            AwakenCardHeading(title: "Sleep debt", kicker: "The last \(SleepMath.debtNights) logged nights", icon: "moon.stars")
            Group {
                if typeSize.isAccessibilitySize {
                    VStack(spacing: 10) {
                        ring
                        readout
                    }
                } else {
                    ZStack {
                        ring
                        readout.frame(maxWidth: 132)
                    }
                }
            }
            .frame(maxWidth: .infinity)

            Divider().overlay(NightPalette.line)
            let layout = typeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 6))
                : AnyLayout(HStackLayout(alignment: .top, spacing: 8))
            layout {
                Label {
                    Text("\(count) of \(SleepMath.debtNights) nights")
                        .frame(maxWidth: .infinity, alignment: .leading)
                } icon: {
                    Circle().fill(NightPalette.mint).frame(width: 6, height: 6)
                        .accessibilityHidden(true)
                }
                Text("\(SleepMath.formatDuration(goal)) goal")
            }
            .font(.caption)
            .foregroundStyle(NightPalette.quiet)
        }
        .awakenCard(glow: true)
    }
}
