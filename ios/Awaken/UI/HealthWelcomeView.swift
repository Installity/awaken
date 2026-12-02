import SwiftUI

struct HealthWelcomeView: View {
    let healthAvailable: Bool
    let isConnecting: Bool
    let connectionError: String?
    let connect: () -> Void
    let finish: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        AwakenPage {
            VStack(alignment: .leading, spacing: 22) {
                Label("Awaken", systemImage: "moon.stars")
                    .font(.headline)
                    .foregroundStyle(NightPalette.sky)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 14) {
                    AwakenTile(icon: "heart.text.square", tint: NightPalette.coral)
                    AwakenHeading(
                        kicker: "Start here",
                        title: "Connect Apple Health",
                        detail: "Bring in the sleep you already track. Awaken uses it to show how much sleep you’re missing and plan around your wake time."
                    )
                    .accessibilityIdentifier("health-welcome")
                }
                .awakenCard(glow: true)

                VStack(alignment: .leading, spacing: 15) {
                    privacyRow(
                        icon: "applewatch", title: "Use the tracker you know",
                        detail: "Import sleep from your Apple Watch or Sleep Cycle when they share sleep with Apple Health."
                    )
                    privacyRow(
                        icon: "lock.shield", title: "Your data stays on this device",
                        detail: "Awaken only asks to read Sleep. You can change access anytime in the Health app."
                    )
                    privacyRow(
                        icon: "pencil.line", title: "Manual logging is always available",
                        detail: "Skip this step now or connect later in Awaken’s Settings."
                    )
                }
                .awakenCard()

                VStack(alignment: .leading, spacing: 10) {
                    if let connectionError {
                        Text(connectionError).font(.footnote).foregroundStyle(NightPalette.coral)
                    }
                    if healthAvailable {
                        Button(action: connect) {
                            if isConnecting {
                                if reduceMotion {
                                    Text("Connecting…")
                                } else {
                                    ProgressView().tint(NightPalette.canvas)
                                        .accessibilityLabel("Connecting to Apple Health")
                                }
                            } else {
                                Label("Connect Apple Health", systemImage: "heart")
                            }
                        }
                        .buttonStyle(AwakenActionStyle())
                        .disabled(isConnecting)
                        .accessibilityIdentifier("connect-health")
                    } else {
                        Text("Apple Health isn’t available on this device. You can still log your sleep in Awaken.")
                            .font(.footnote)
                            .foregroundStyle(NightPalette.amber)
                            .accessibilityIdentifier("health-unavailable")
                    }

                    Button(healthAvailable ? "Continue without Apple Health" : "Continue to Awaken", action: finish)
                        .buttonStyle(AwakenActionStyle(prominent: !healthAvailable))
                        .disabled(isConnecting)
                        .accessibilityIdentifier("skip-health")
                }
            }
            .padding(.top, 12)
            .foregroundStyle(NightPalette.ink)
        }
    }

    private func privacyRow(icon: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 11) {
            AwakenTile(icon: icon, tint: NightPalette.lavender)
            VStack(alignment: .leading, spacing: 3) {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(NightPalette.ink)
                Text(detail).font(.footnote).foregroundStyle(NightPalette.quiet)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
