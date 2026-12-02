import AwakenCore
import Foundation
import Observation
import WidgetKit

struct AppJournalNight: Identifiable {
    fileprivate let night: SleepNight
    let isManual: Bool

    init(night: SleepNight, isManual: Bool) {
        self.night = night
        self.isManual = isManual
    }

    var id: Date { wakeDate }
    var date: Date { wakeDate }
    var wakeDate: Date { night.date }
    var bedtime: Date { night.bedtime }
    var wakeTime: Date { night.wakeTime }
    var bedtimeMinutes: Int { SleepMath.minutesSinceMidnight(bedtime) }
    var wakeMinutes: Int { SleepMath.minutesSinceMidnight(wakeTime) }
    var sleptMinutes: Int { night.sleptMinutes }
}

@MainActor
@Observable
final class AppModel {
    private enum Preference {
        static let sleepNeed = "awaken.sleepNeedMinutes"
        static let sourceFilter = "awaken.sleepSourceFilter"
        static let onboarding = "awaken.healthOnboardingCompleted"
        static let requestedHealthAccess = "awaken.requestedHealthReadAccess"
        static let lastSync = "awaken.lastHealthSync"
    }

    @ObservationIgnored private let preferences: UserDefaults
    @ObservationIgnored private let health = HealthSleepStore()
    @ObservationIgnored private let journal: LocalSleepJournal
    @ObservationIgnored private let publishesWidgetSnapshot: Bool
    @ObservationIgnored private var healthSamples: [SleepSample] = []
    private var importedNights: [SleepNight] = []
    private var manualEntries: [ManualSleepEntry] = []
    private var preferredSleepNeedMinutes: Int
    private var preferredSourceFilter: SleepSourceFilter
    private var healthError: String?
    private var checkedHealthThisLaunch = false

    private(set) var lastSync: Date?
    private(set) var isSyncing = false
    private(set) var hasCompletedOnboarding: Bool
    private(set) var hasRequestedHealthAccess: Bool
    private(set) var journalLoadError: String?

    init(preferences: UserDefaults = .standard, journalURL: URL? = nil) {
        self.preferences = preferences
        journal = LocalSleepJournal(overrideURL: journalURL)
        publishesWidgetSnapshot = preferences === UserDefaults.standard && journalURL == nil
        preferredSleepNeedMinutes = Self.clampNeed(
            preferences.object(forKey: Preference.sleepNeed) as? Int ?? SleepMath.defaultNeedMinutes
        )
        preferredSourceFilter = preferences.string(forKey: Preference.sourceFilter)
            .flatMap(SleepSourceFilter.init(rawValue:)) ?? .all
        hasCompletedOnboarding = preferences.bool(forKey: Preference.onboarding)
        hasRequestedHealthAccess = preferences.bool(forKey: Preference.requestedHealthAccess)
        lastSync = preferences.object(forKey: Preference.lastSync) as? Date
        restoreJournalIfNeeded()
    }

    var sleepNeedMinutes: Int {
        get { preferredSleepNeedMinutes }
        set {
            let need = Self.clampNeed(newValue)
            guard need != preferredSleepNeedMinutes else { return }
            preferredSleepNeedMinutes = need
            preferences.set(need, forKey: Preference.sleepNeed)
            publishWidgetSnapshot()
        }
    }

    var sourceFilter: SleepSourceFilter {
        get { preferredSourceFilter }
        set {
            guard newValue != preferredSourceFilter else { return }
            preferredSourceFilter = newValue
            preferences.set(newValue.rawValue, forKey: Preference.sourceFilter)
            updateImportedNights()
            publishWidgetSnapshot()
        }
    }

    var nights: [AppJournalNight] {
        let calendar = Self.localCalendar
        let manualNights = manualEntries.compactMap { $0.night(in: calendar) }
        let manualDays = Set(manualNights.map(\.date))
        return SleepNight.merged(imported: importedNights, manual: manualNights, calendar: calendar)
            .map { AppJournalNight(night: $0, isManual: manualDays.contains($0.date)) }
    }

    var debtMinutes: Int {
        SleepMath.sleepDebt(nights.map(\.night), needMinutes: sleepNeedMinutes)
    }

    var scheduleWakeMinutes: Int {
        nights.first?.wakeMinutes ?? SleepMath.defaultWakeMinutes
    }

    var isHealthAvailable: Bool { health.isAvailable }

    var healthStatusMessage: String {
        if !isHealthAvailable {
            return "Apple Health isn’t available on this device. You can still log sleep by hand."
        }
        if isSyncing { return "Checking Apple Health…" }
        if let healthError { return healthError }
        if !hasRequestedHealthAccess {
            return "Connect Apple Health to import sleep from Apple Watch, Sleep Cycle, and other sources."
        }
        if !checkedHealthThisLaunch { return "Sync to check for sleep in Apple Health." }
        if importedNights.isEmpty {
            return "No overnight sleep is available for this source. Check Awaken’s Sleep access in the Health app, or log a night by hand."
        }
        return "Imported sleep is up to date."
    }

    func requestHealthAccess() async {
        guard isHealthAvailable, !isSyncing, !Task.isCancelled else { return }
        isSyncing = true
        healthError = nil
        defer { isSyncing = false }
        do {
            try await requestReadAccess()
        } catch {
            guard !Task.isCancelled else { return }
            healthError = "Couldn’t request Sleep access. Try again, or log a night by hand."
            return
        }
        await importHealthSleep()
    }

    func skipHealthOnboarding() {
        hasCompletedOnboarding = true
        preferences.set(true, forKey: Preference.onboarding)
    }

    func syncNow() async {
        guard isHealthAvailable, !isSyncing, !Task.isCancelled else { return }
        if !hasRequestedHealthAccess {
            await requestHealthAccess()
            return
        }
        isSyncing = true
        healthError = nil
        defer { isSyncing = false }
        await importHealthSleep()
    }

    func refreshOnForeground() async {
        guard !Task.isCancelled else { return }
        if journalLoadError != nil { restoreJournalIfNeeded() }
        if hasRequestedHealthAccess { await syncNow() }
        publishWidgetSnapshot()
    }

    func saveManualNight(wakeDate: Date, bedtime: Date, wakeTime: Date) throws {
        let calendar = Self.localCalendar
        try saveManualNight(
            wakeDate: wakeDate,
            bedtimeMinutes: SleepMath.minutesSinceMidnight(bedtime, calendar: calendar),
            wakeMinutes: SleepMath.minutesSinceMidnight(wakeTime, calendar: calendar)
        )
    }

    func saveManualNight(wakeDate: Date, bedtimeMinutes: Int, wakeMinutes: Int) throws {
        let calendar = Self.localCalendar
        let date = calendar.startOfDay(for: wakeDate)
        guard date <= calendar.startOfDay(for: .now) || importedNights.contains(where: { $0.date == date }),
              let day = ManualSleepEntry.WakeDay(date, calendar: calendar)
        else { throw JournalError.invalidWakeDate }

        let entry = ManualSleepEntry(wakeDay: day, bedtimeMinutes: bedtimeMinutes, wakeMinutes: wakeMinutes)
        guard entry.night(in: calendar) != nil else { throw JournalError.invalidTimes }

        try requireReadableJournal()
        var updated = manualEntries.filter { $0.wakeDay != day }
        updated.append(entry)
        try persistJournal(updated)
    }

    func removeManualNight(wakeDate: Date) throws {
        guard let day = ManualSleepEntry.WakeDay(wakeDate, calendar: Self.localCalendar)
        else { throw JournalError.invalidWakeDate }
        try requireReadableJournal()
        let updated = manualEntries.filter { $0.wakeDay != day }
        if updated.count != manualEntries.count { try persistJournal(updated) }
    }

    #if DEBUG && targetEnvironment(simulator)
    func loadSampleHealthData() async {
        guard isHealthAvailable, !isSyncing, !Task.isCancelled else { return }
        isSyncing = true
        healthError = nil
        defer { isSyncing = false }
        do {
            if !hasRequestedHealthAccess { try await requestReadAccess() }
            try await health.loadSampleData(calendar: Self.localCalendar, now: .now)
            guard !Task.isCancelled else { return }
            sourceFilter = .all
        } catch {
            guard !Task.isCancelled else { return }
            healthError = "Sample data wasn’t loaded. \(error.localizedDescription)"
            return
        }
        await importHealthSleep()
    }
    #endif

    private func requestReadAccess() async throws {
        try await health.requestReadAccess()
        try Task.checkCancellation()
        hasRequestedHealthAccess = true
        preferences.set(true, forKey: Preference.requestedHealthAccess)
        skipHealthOnboarding()
    }

    private func importHealthSleep() async {
        do {
            try Task.checkCancellation()
            let samples = try await health.sleepSamples(endingBy: .now)
            try Task.checkCancellation()
            healthSamples = samples
            updateImportedNights()
            checkedHealthThisLaunch = true
            let now = Date.now
            lastSync = now
            preferences.set(now, forKey: Preference.lastSync)
            publishWidgetSnapshot()
        } catch {
            guard !Task.isCancelled else { return }
            healthError = "Couldn’t check Apple Health. Try syncing again, or log a night by hand."
        }
    }

    private func updateImportedNights() {
        importedNights = SleepImport.nights(
            from: healthSamples, filter: sourceFilter, calendar: Self.localCalendar
        )
    }

    private func restoreJournalIfNeeded() {
        do {
            manualEntries = try journal.load()
            journalLoadError = nil
        } catch {
            journalLoadError = "Your sleep journal couldn’t be opened. Unlock your device and try again."
        }
    }

    private func requireReadableJournal() throws {
        if journalLoadError != nil { restoreJournalIfNeeded() }
        if journalLoadError != nil { throw JournalError.readFailed }
    }

    private func persistJournal(_ entries: [ManualSleepEntry]) throws {
        do {
            try journal.save(entries)
            manualEntries = entries
        } catch {
            throw JournalError.writeFailed
        }
        publishWidgetSnapshot()
    }

    private func publishWidgetSnapshot() {
        guard publishesWidgetSnapshot, journalLoadError == nil, !Task.isCancelled else { return }
        // Don't replace a prior Health summary while this launch is still missing imported nights.
        guard !hasRequestedHealthAccess || checkedHealthThisLaunch || (lastSync == nil && !isSyncing) else { return }
        let snapshot = WidgetSnapshot(
            nights: nights.map(\.night), needMinutes: sleepNeedMinutes, calendar: Self.localCalendar
        )
        if WidgetSnapshotStore.write(snapshot) {
            WidgetCenter.shared.reloadAllTimelines()
        }
    }

    private static func clampNeed(_ minutes: Int) -> Int {
        min(SleepMath.maxNeedMinutes, max(SleepMath.minNeedMinutes, minutes))
    }

    private static var localCalendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .autoupdatingCurrent
        return calendar
    }
}

private enum JournalError: LocalizedError {
    case invalidWakeDate
    case invalidTimes
    case readFailed
    case writeFailed

    var errorDescription: String? {
        switch self {
        case .invalidWakeDate: "Choose a wake date that isn’t in the future."
        case .invalidTimes: "Bedtime and wake time must be different."
        case .readFailed: "Your sleep journal couldn’t be opened. Unlock your device and try again."
        case .writeFailed: "Your change couldn’t be saved. Please try again."
        }
    }
}
