import AwakenCore
import SwiftUI

struct SettingsView: View {
    @Bindable var model: AppModel

    var body: some View {
        AwakenPage {
            AwakenHeading(
                kicker: "Preferences",
                title: "Make it yours",
                detail: "Choose a sleep goal and decide where Awaken gets your nights."
            )
            healthCard
            healthSourcesCard
            goalCard
            VStack(alignment: .leading, spacing: 9) {
                AwakenCardHeading(
                    title: "Your sleep stays here", kicker: "Privacy", icon: "lock.shield", tint: NightPalette.mint
                )
                Text("Awaken reads sleep from Apple Health and saves manual logs on this device. No account or upload is needed.")
                    .font(.subheadline)
                    .foregroundStyle(NightPalette.quiet)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .awakenCard()
        }
    }

    private var healthCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            AwakenCardHeading(title: "Apple Health", kicker: "Sleep import", icon: "heart.text.square", tint: NightPalette.coral)

            Text(model.healthStatusMessage)
                .font(.subheadline)
                .foregroundStyle(NightPalette.quiet)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("health-status")

            LabeledContent("Sleep source") {
                Picker("Sleep source", selection: $model.sourceFilter) {
                    ForEach(SleepSourceFilter.allCases) { source in
                        Text(source.title).tag(source)
                    }
                }
                .pickerStyle(.menu)
                .labelsHidden()
                .accessibilityIdentifier("sleep-source")
                .disabled(!model.isHealthAvailable || model.isSyncing)
            }
            .frame(minHeight: 44)

            Divider().overlay(NightPalette.line)

            LabeledContent("Last sync") {
                if let date = model.lastSync {
                    Text(date.formatted(date: .abbreviated, time: .shortened))
                } else {
                    Text("Not yet synced")
                }
            }
            .font(.footnote)
            .foregroundStyle(NightPalette.quiet)
            .accessibilityIdentifier("last-health-sync")

            if model.isHealthAvailable {
                Button {
                    Task { await model.syncNow() }
                } label: {
                    Label(model.isSyncing ? "Checking Apple Health…" : "Sync now", systemImage: "arrow.clockwise")
                }
                .buttonStyle(AwakenActionStyle())
                .disabled(model.isSyncing)
                .accessibilityIdentifier("sync-health")

                #if DEBUG && targetEnvironment(simulator)
                Button {
                    Task { await model.loadSampleHealthData() }
                } label: {
                    Label("Load sample Health data", systemImage: "waveform.badge.plus")
                }
                .buttonStyle(AwakenActionStyle(prominent: false))
                .disabled(model.isSyncing)
                .accessibilityIdentifier("load-sample-health")
                #endif
            }
        }
        .awakenCard()
    }

    private var healthSourcesCard: some View {
        let sources = model.healthSleepSources
        return VStack(alignment: .leading, spacing: 10) {
            AwakenCardHeading(
                title: "Sources in Apple Health", kicker: "Sleep data", icon: "list.bullet", tint: NightPalette.coral
            )
            Text("Sleep samples Awaken can read from the last 14 nights, regardless of the selected source.")
                .font(.footnote)
                .foregroundStyle(NightPalette.quiet)
                .fixedSize(horizontal: false, vertical: true)

            if sources.isEmpty {
                Text("No recent sources found. Sync Apple Health to check for sleep samples.")
                    .font(.footnote)
                    .foregroundStyle(NightPalette.quiet)
                    .fixedSize(horizontal: false, vertical: true)
            }

            ForEach(sources) { source in
                Divider().overlay(NightPalette.line)
                VStack(alignment: .leading, spacing: 4) {
                    Text(source.id.name.isEmpty ? "Unknown source" : source.id.name)
                        .font(.subheadline.weight(.semibold))
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Bundle ID: \(source.id.bundleIdentifier.isEmpty ? "Unknown" : source.id.bundleIdentifier)")
                        Text("Product type: \(source.id.productType ?? "Unknown")")
                        Text("Classified as: \(classification(source.kind))")
                        Text(source.count == 1 ? "1 sample" : "\(source.count) samples")
                    }
                    .font(.caption)
                    .foregroundStyle(NightPalette.quiet)
                }
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityElement(children: .combine)
            }
        }
        .awakenCard()
    }

    private func classification(_ kind: SleepSourceKind) -> String {
        if case .other = kind { return "Other" }
        return kind.title
    }

    private var goalCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            AwakenCardHeading(title: "Sleep need", kicker: "Nightly goal", icon: "bed.double", tint: NightPalette.lavender)

            Stepper(
                value: $model.sleepNeedMinutes,
                in: SleepMath.minNeedMinutes...SleepMath.maxNeedMinutes,
                step: 15
            ) {
                Text(SleepMath.formatDuration(model.sleepNeedMinutes))
                    .font(.title2.monospacedDigit().weight(.semibold))
                    .foregroundStyle(NightPalette.ink)
                    .accessibilityLabel("Nightly sleep goal")
                    .accessibilityValue(SleepMath.formatDuration(model.sleepNeedMinutes))
            }
            .accessibilityIdentifier("sleep-need")

            Text("Start with the amount of sleep you need to feel rested. Changes apply to your debt and schedule right away.")
                .font(.footnote)
                .foregroundStyle(NightPalette.quiet)
                .fixedSize(horizontal: false, vertical: true)
        }
        .awakenCard()
    }
}
