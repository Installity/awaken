import SwiftUI

struct JournalNight: Identifiable {
    let date: Date
    let bedtime: Int
    let wake: Int
    let slept: Int
    let isManual: Bool

    var id: Date { date }
}

struct JournalView: View {
    let nights: [JournalNight]
    let timeLabel: (Int) -> String
    let durationLabel: (Int) -> String
    let sleepDuration: (Int, Int) -> Int
    let save: (Date, Int, Int) throws -> Void
    let remove: (Date) throws -> Void

    @State private var editing: NightEditorSelection?

    var body: some View {
        AwakenPage {
            AwakenHeading(
                kicker: "Sleep journal",
                title: "Log your sleep",
                detail: "See what came in from Apple Health, or add a night yourself."
            )
            Button {
                editing = NightEditorSelection(night: nil)
            } label: {
                Label("Log a night", systemImage: "plus")
            }
            .buttonStyle(AwakenActionStyle())
            .accessibilityIdentifier("add-night")

            VStack(alignment: .leading, spacing: 12) {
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
                        Button {
                            editing = NightEditorSelection(night: night)
                        } label: {
                            nightRow(night)
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint(night.isManual ? "Edit manual entry" : "Add a manual correction")
                        .accessibilityIdentifier("journal-night")
                    }
                }
            }
            .awakenCard()
        }
        .sheet(item: $editing) { selection in
            NightEditor(
                night: selection.night, durationLabel: durationLabel,
                sleepDuration: sleepDuration, save: save, remove: remove
            )
        }
    }

    private func nightRow(_ night: JournalNight) -> some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 12) {
                nightDetails(night)
                Spacer(minLength: 4)
                nightTotal(night, alignment: .trailing)
            }
            VStack(alignment: .leading, spacing: 6) {
                nightDetails(night)
                nightTotal(night, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private func nightDetails(_ night: JournalNight) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(night.date.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day().year()))
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(NightPalette.ink)
            Text("\(timeLabel(night.bedtime)) to \(timeLabel(night.wake))")
                .font(.footnote.monospacedDigit())
                .foregroundStyle(NightPalette.quiet)
        }
    }

    private func nightTotal(_ night: JournalNight, alignment: HorizontalAlignment) -> some View {
        HStack(alignment: .center, spacing: 8) {
            VStack(alignment: alignment, spacing: 4) {
                Text(durationLabel(night.slept))
                    .font(.subheadline.monospacedDigit().weight(.semibold))
                    .foregroundStyle(NightPalette.sky)
                Text(night.isManual ? "Manual" : "Apple Health")
                    .font(.caption)
                    .foregroundStyle(NightPalette.quiet)
            }
            Image(systemName: "pencil")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(NightPalette.sky)
                .accessibilityHidden(true)
        }
    }
}

private struct NightEditorSelection: Identifiable {
    let night: JournalNight?
    let id = UUID()
}

private struct NightEditor: View {
    let night: JournalNight?
    let durationLabel: (Int) -> String
    let sleepDuration: (Int, Int) -> Int
    let save: (Date, Int, Int) throws -> Void
    let remove: (Date) throws -> Void

    @Environment(\.dismiss) private var dismiss
    @Environment(\.calendar) private var calendar
    @State private var date: Date
    @State private var bedtime: Date
    @State private var wake: Date
    @State private var confirmRemoval = false
    @State private var errorMessage: String?

    init(
        night: JournalNight?, durationLabel: @escaping (Int) -> String, sleepDuration: @escaping (Int, Int) -> Int,
        save: @escaping (Date, Int, Int) throws -> Void, remove: @escaping (Date) throws -> Void
    ) {
        self.night = night
        self.durationLabel = durationLabel
        self.sleepDuration = sleepDuration
        self.save = save
        self.remove = remove

        let date = night?.date ?? Date()
        _date = State(initialValue: date)
        _bedtime = State(initialValue: Self.clockDate(for: night?.bedtime ?? 23 * 60))
        _wake = State(initialValue: Self.clockDate(for: night?.wake ?? 7 * 60))
    }

    var body: some View {
        NavigationStack {
            AwakenPage {
                VStack(alignment: .leading, spacing: 14) {
                    Text("Choose the date you woke up. If Apple Health has a night on that date, this entry takes precedence.")
                        .font(.subheadline)
                        .foregroundStyle(NightPalette.quiet)
                        .fixedSize(horizontal: false, vertical: true)

                    DatePicker("Wake date", selection: $date, in: ...latestDate, displayedComponents: .date)
                        .accessibilityIdentifier("night-date")
                    Divider().overlay(NightPalette.line)
                    DatePicker("Bedtime", selection: $bedtime, displayedComponents: .hourAndMinute)
                        .accessibilityIdentifier("night-bedtime")
                    DatePicker("Wake time", selection: $wake, displayedComponents: .hourAndMinute)
                        .accessibilityIdentifier("night-wake")
                    Divider().overlay(NightPalette.line)

                    LabeledContent("Time asleep", value: durationLabel(duration))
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
                    perform { try save(date, minutes(at: bedtime), minutes(at: wake)) }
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
                    if let night { perform { try remove(night.date) } }
                }
            } message: {
                Text("If there is an Apple Health night on this date, it will appear again.")
            }
        }
    }

    private var latestDate: Date { max(night?.date ?? .distantPast, Date()) }

    private var duration: Int { sleepDuration(minutes(at: bedtime), minutes(at: wake)) }

    private func minutes(at date: Date) -> Int {
        let parts = calendar.dateComponents([.hour, .minute], from: date)
        return (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
    }

    private static func clockDate(for minutes: Int) -> Date {
        let calendar = Calendar.current
        let reference = Date(timeIntervalSinceReferenceDate: 0)
        return calendar.date(bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: reference) ?? reference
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
