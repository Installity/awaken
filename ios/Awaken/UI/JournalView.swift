import AwakenCore
import SwiftUI

struct JournalView: View {
    let nights: [AppJournalNight]
    let debtMinutes: Int
    let loadError: String?
    let save: (Date, Date, Date) throws -> Void
    let remove: (Date) throws -> Void

    @State private var editing: NightEditorSelection?

    var body: some View {
        AwakenPage {
            AwakenHeading(
                kicker: "Sleep journal",
                title: "Log your sleep",
                detail: "See what came in from Apple Health, or add a night yourself."
            )
            LabeledContent("Sleep debt", value: SleepMath.formatDuration(debtMinutes))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(NightPalette.sky)
                .accessibilityIdentifier("journal-debt")

            Button {
                editing = NightEditorSelection(night: nil)
            } label: {
                Label("Log a night", systemImage: "plus")
            }
            .buttonStyle(AwakenActionStyle())
            .accessibilityIdentifier("add-night")

            if let loadError {
                Text(loadError).font(.footnote).foregroundStyle(NightPalette.coral)
            }

            LazyVStack(alignment: .leading, spacing: 12) {
                AwakenCardHeading(title: "Recent nights", kicker: "Your history", icon: "moon.zzz", tint: NightPalette.sky)
                if nights.isEmpty {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("Nothing logged yet").font(.subheadline.weight(.semibold))
                        Text("Log a night here or connect Apple Health in Settings.")
                            .font(.footnote)
                            .foregroundStyle(NightPalette.quiet)
                    }
                    .padding(.vertical, 8)
                    .accessibilityIdentifier("empty-journal")
                } else {
                    ForEach(nights) { night in
                        Divider().overlay(NightPalette.line)
                        if night.wakeDate <= .now {
                            Button {
                                editing = NightEditorSelection(night: night)
                            } label: {
                                nightRow(night, editable: true)
                            }
                            .buttonStyle(.plain)
                            .accessibilityHint(night.isManual ? "Edit manual entry" : "Add a manual correction")
                            .accessibilityIdentifier("journal-night")
                        } else {
                            nightRow(night, editable: false)
                        }
                    }
                }
            }
            .awakenCard()
        }
        .sheet(item: $editing) { selection in
            NightEditor(night: selection.night, save: save, remove: remove)
        }
    }

    private func nightRow(_ night: AppJournalNight, editable: Bool) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 12) {
                nightDetails(night)
                Spacer(minLength: 4)
                nightTotal(night, alignment: .trailing, editable: editable)
            }
            VStack(alignment: .leading, spacing: 6) {
                nightDetails(night)
                nightTotal(night, alignment: .leading, editable: editable)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private func nightDetails(_ night: AppJournalNight) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(night.wakeDate.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day().year()))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(NightPalette.ink)
            Text("\(timeLabel(night.bedtime)) to \(timeLabel(night.wakeTime))")
                .font(.footnote.monospacedDigit())
                .foregroundStyle(NightPalette.quiet)
        }
    }

    private func timeLabel(_ date: Date) -> String {
        SleepMath.formatTime(SleepMath.minutesSinceMidnight(date))
    }

    private func nightTotal(_ night: AppJournalNight, alignment: HorizontalAlignment, editable: Bool) -> some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: alignment, spacing: 4) {
                Text(SleepMath.formatDuration(night.sleptMinutes))
                    .font(.subheadline.monospacedDigit().weight(.semibold))
                    .foregroundStyle(NightPalette.sky)
                sourceChip(night)
            }
            if editable {
                Image(systemName: "pencil")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(NightPalette.sky)
                    .accessibilityHidden(true)
            }
        }
    }

    private func sourceChip(_ night: AppJournalNight) -> some View {
        let titles = night.isManual ? ["Manual"] : night.sources.map(\.title)
        let names = titles.isEmpty ? ["Unknown source"] : titles

        return HStack(spacing: 4) {
            if night.isManual {
                Image(systemName: "person")
            } else if night.sources.isEmpty {
                Image(systemName: "heart")
            } else {
                ForEach(night.sources.prefix(2), id: \.self) { source in
                    Image(systemName: sourceIcon(source))
                }
            }
            Text(names.joined(separator: " + "))
                .fixedSize(horizontal: false, vertical: true)
        }
        .font(.caption)
        .foregroundStyle(NightPalette.quiet)
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(NightPalette.line, in: Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(night.isManual ? "Manual" : "Recorded by \(names.formatted(.list(type: .and)))")
    }

    private func sourceIcon(_ source: SleepSourceKind) -> String {
        switch source {
        case .appleWatch: "applewatch"
        case .sleepCycle: "waveform"
        case .iPhone: "iphone"
        case .other: "heart"
        }
    }
}

private struct NightEditorSelection: Identifiable {
    let night: AppJournalNight?
    let id = UUID()
}

private struct NightEditor: View {
    let night: AppJournalNight?
    let save: (Date, Date, Date) throws -> Void
    let remove: (Date) throws -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.calendar) private var calendar
    @State private var date: Date
    @State private var bedtime: Date
    @State private var wake: Date
    @State private var confirmRemoval = false
    @State private var errorMessage: String?

    init(
        night: AppJournalNight?, save: @escaping (Date, Date, Date) throws -> Void,
        remove: @escaping (Date) throws -> Void
    ) {
        self.night = night
        self.save = save
        self.remove = remove

        let date = night?.wakeDate ?? .now
        _date = State(initialValue: date)
        _bedtime = State(initialValue: night?.bedtime ?? Self.clockDate(for: 23))
        _wake = State(initialValue: night?.wakeTime ?? Self.clockDate(for: 7))
    }

    var body: some View {
        NavigationStack {
            AwakenPage {
                VStack(alignment: .leading, spacing: 14) {
                    Text(night == nil
                         ? "Choose the date you woke up. If Apple Health has a night on that date, this entry takes precedence."
                         : "Changes are saved as a manual entry. They don’t change the original record in Apple Health.")
                        .font(.subheadline)
                        .foregroundStyle(NightPalette.quiet)
                        .fixedSize(horizontal: false, vertical: true)

                    if night == nil {
                        DatePicker("Wake date", selection: $date, in: ...Date.now, displayedComponents: .date)
                            .accessibilityIdentifier("night-date")
                    } else {
                        LabeledContent("Wake date", value: date.formatted(date: .abbreviated, time: .omitted))
                    }
                    Divider().overlay(NightPalette.line)
                    DatePicker("Bedtime", selection: $bedtime, displayedComponents: .hourAndMinute)
                        .accessibilityIdentifier("night-bedtime")
                    DatePicker("Wake time", selection: $wake, displayedComponents: .hourAndMinute)
                        .accessibilityIdentifier("night-wake")
                    Divider().overlay(NightPalette.line)

                    LabeledContent("Time asleep", value: SleepMath.formatDuration(duration))
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(NightPalette.sky)

                    if duration == 0 {
                        Text("Bedtime and wake time must be different.")
                            .font(.footnote)
                            .foregroundStyle(NightPalette.amber)
                    }
                }
                .awakenCard()

                if let errorMessage {
                    Text(errorMessage).foregroundStyle(NightPalette.coral).font(.footnote)
                }

                Button(night == nil ? "Save night" : "Save changes") {
                    perform { try save(date, bedtime, wake) }
                }
                .buttonStyle(AwakenActionStyle())
                .disabled(duration == 0)
                .accessibilityIdentifier("save-night")

                if night?.isManual == true {
                    Button("Delete manual entry", role: .destructive) { confirmRemoval = true }
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .accessibilityIdentifier("delete-night")
                }
            }
            .foregroundStyle(NightPalette.ink)
            .navigationTitle(night == nil ? "New night" : "Edit night")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .toolbarBackground(NightPalette.panel, for: .navigationBar)
            .toolbarBackground(.visible, for: .navigationBar)
            .confirmationDialog("Delete this manual entry?", isPresented: $confirmRemoval, titleVisibility: .visible) {
                Button("Delete entry", role: .destructive) {
                    if let night { perform { try remove(night.wakeDate) } }
                }
            } message: {
                Text("If there is an Apple Health night on this date, it will appear again.")
            }
        }
    }

    private var duration: Int {
        SleepMath.sleepDuration(
            bedtimeMinutes: SleepMath.minutesSinceMidnight(bedtime, calendar: calendar),
            wakeMinutes: SleepMath.minutesSinceMidnight(wake, calendar: calendar)
        )
    }

    private static func clockDate(for hour: Int) -> Date {
        let reference = Date(timeIntervalSinceReferenceDate: 0)
        return Calendar.current.date(bySettingHour: hour, minute: 0, second: 0, of: reference) ?? reference
    }

    private func perform(_ action: () throws -> Void) {
        do {
            try action()
            dismiss()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
