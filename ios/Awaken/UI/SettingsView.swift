import AwakenCore
import SwiftUI

struct SettingsView: View {
    @Bindable var model: AppModel
    @State private var showsCalibration = false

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
            calibrationRow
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
        .sheet(isPresented: $showsCalibration) {
            SleepDebtCalibrationEditor(model: model)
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

            Picker("Sleep need mode", selection: $model.sleepNeedMode) {
                Text("Automatic (estimated)").tag(SleepNeedMode.automatic)
                Text("Manual").tag(SleepNeedMode.manual)
            }
            .pickerStyle(.menu)
            .accessibilityValue(model.sleepNeedMode == .automatic ? "Automatic (estimated)" : "Manual")
            .accessibilityIdentifier("sleep-need-mode")

            if model.sleepNeedMode == .manual {
                Stepper(
                    value: Binding(get: { model.manualSleepNeedMinutes }, set: { model.setManualSleepNeed($0) }),
                    in: SleepMath.minNeedMinutes...SleepMath.maxNeedMinutes,
                    step: 15
                ) {
                    Text(SleepMath.formatDuration(model.sleepNeedMinutes))
                        .font(.title2.monospacedDigit().weight(.semibold))
                        .accessibilityLabel("Nightly sleep goal")
                        .accessibilityValue(SleepMath.formatDuration(model.sleepNeedMinutes))
                }
                .accessibilityIdentifier("sleep-need")
            }

            LabeledContent("Estimated need", value: SleepMath.formatDuration(model.sleepNeedEstimate.minutes))
                .font(.subheadline)
            Text(model.sleepNeedEstimate.isFallback
                 ? "Automatic uses 8 hours until Apple Health has enough sleep history to estimate your need."
                 : "Based on longer nights after stretches of shorter sleep in Apple Health.")
                .font(.footnote)
                .foregroundStyle(NightPalette.quiet)
                .fixedSize(horizontal: false, vertical: true)
        }
        .awakenCard()
    }

    private var calibrationRow: some View {
        Button {
            showsCalibration = true
        } label: {
            HStack {
                Label("Calibrate sleep debt", systemImage: "slider.horizontal.3")
                    .font(.subheadline.weight(.semibold))
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(NightPalette.sky)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
            .awakenCard()
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("calibrate-debt")
    }
}

private struct SleepDebtCalibrationEditor: View {
    let model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var hours: Int
    @State private var minutes: Int
    @State private var error: String?

    init(model: AppModel) {
        self.model = model
        let debt = model.debtMinutes
        _hours = State(initialValue: debt / 60)
        _minutes = State(initialValue: debt % 60)
    }

    var body: some View {
        NavigationStack {
            AwakenPage {
                AwakenHeading(
                    kicker: "Sleep balance",
                    title: "Match your sleep debt",
                    detail: "Enter the debt shown in another app. The adjustment fades as you log new nights."
                )
                VStack(spacing: 8) {
                    Text(SleepMath.formatDuration(hours * 60 + minutes))
                        .font(.title2.monospacedDigit().weight(.semibold))
                        .accessibilityIdentifier("calibration-value")

                    HStack(spacing: 4) {
                        Picker("Hours", selection: $hours) {
                            ForEach(0...max(14 * 14, hours), id: \.self) { Text("\($0) h").tag($0) }
                        }
                        Picker("Minutes", selection: $minutes) {
                            ForEach(0..<60, id: \.self) { Text("\($0) m").tag($0) }
                        }
                    }
                    .pickerStyle(.wheel)
                    .frame(height: 148)
                    .clipped()
                }
                .awakenCard()

                if let error {
                    Text(error).font(.footnote).foregroundStyle(NightPalette.coral)
                }
                Button("Save") { update(hours * 60 + minutes) }
                    .buttonStyle(AwakenActionStyle())
                Button("Reset to calculated") { update(nil) }
                    .buttonStyle(AwakenActionStyle(prominent: false))
                    .disabled(model.debtCalibration == nil)
            }
            .foregroundStyle(NightPalette.ink)
            .navigationTitle("Calibrate sleep debt")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .toolbarBackground(NightPalette.panel, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
        }
    }

    private func update(_ targetMinutes: Int?) {
        do {
            try model.updateDebtCalibration(targetMinutes: targetMinutes)
            dismiss()
        } catch {
            self.error = error.localizedDescription
        }
    }
}
