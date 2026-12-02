import AwakenCore
import Foundation
import Observation
import WidgetKit

struct AppJournalNight: Identifiable {
    let night: SleepNight
    let isManual: Bool
    let sources: [SleepSourceKind]

    init(night: SleepNight, isManual: Bool, sources: [SleepSourceKind]) {
        self.night = night
        self.isManual = isManual
        self.sources = sources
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

struct HealthSleepSource: Identifiable {
    struct ID: Hashable {
        let name: String
        let bundleIdentifier: String
        let productType: String?
    }

    let id: ID
    let kind: SleepSourceKind
    let count: Int
}

enum SleepNeedMode: String, CaseIterable {
    case automatic, manual
}

@MainActor
@Observable
final class AppModel {
    private enum Preference {
        static let sleepNeed = "awaken.sleepNeedMinutes"
        static let sleepNeedMode = "awaken.sleepNeedMode"
        static let sourceFilter = "awaken.sleepSourceFilter"
        static let onboarding = "awaken.healthOnboardingCompleted"
        static let requestedHealthAccess = "awaken.requestedHealthReadAccess"
        static let lastSync = "awaken.lastHealthSync"
    }

    @ObservationIgnored private let preferences: UserDefaults
    @ObservationIgnored private let health = HealthSleepStore()
    @ObservationIgnored private let journal: LocalSleepJournal
    @ObservationIgnored private let snapshotStore: WidgetSnapshotStore
    @ObservationIgnored private let reloadsWidgets: Bool
    private var healthSamples: [SleepSample] = []
    private var importedNights: [SleepNight] = []
    private var importedSources: [Date: [SleepSourceKind]] = [:]
    private var importedNaps: [Date: Int] = [:]
    private var manualEntries: [ManualSleepEntry] = []
    private var preferredSleepNeedMode: SleepNeedMode
    private(set) var manualSleepNeedMinutes: Int
    private(set) var sleepNeedEstimate = SleepNeedEstimate(nights: [], endingAt: .now)
    private(set) var debtCalibration: SleepDebtCalibration?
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
        reloadsWidgets = journalURL == nil
        snapshotStore = WidgetSnapshotStore(
            overrideURL: journalURL?.deletingLastPathComponent().appendingPathComponent("snapshot.json")
        )
        debtCalibration = snapshotStore.read()?.debtCalibration
        let savedNeed = preferences.object(forKey: Preference.sleepNeed) as? Int
        manualSleepNeedMinutes = Self.clampNeed(savedNeed ?? SleepMath.defaultNeedMinutes)
        preferredSleepNeedMode = preferences.string(forKey: Preference.sleepNeedMode)
            .flatMap(SleepNeedMode.init(rawValue:)) ?? (savedNeed == nil ? .automatic : .manual)
        preferredSourceFilter = preferences.string(forKey: Preference.sourceFilter)
            .flatMap(SleepSourceFilter.init(rawValue:)) ?? .all
        hasCompletedOnboarding = preferences.bool(forKey: Preference.onboarding)
        hasRequestedHealthAccess = preferences.bool(forKey: Preference.requestedHealthAccess)
        lastSync = preferences.object(forKey: Preference.lastSync) as? Date
        restoreJournalIfNeeded()
    }

    var sleepNeedMinutes: Int {
        sleepNeedMode == .automatic ? sleepNeedEstimate.minutes : manualSleepNeedMinutes
    }

    var sleepNeedMode: SleepNeedMode {
        get { preferredSleepNeedMode }
        set {
            guard newValue != preferredSleepNeedMode else { return }
            preferredSleepNeedMode = newValue
            preferences.set(newValue.rawValue, forKey: Preference.sleepNeedMode)
            publishWidgetSnapshot()
        }
    }

    func setManualSleepNeed(_ minutes: Int) {
        let need = Self.clampNeed(minutes)
        guard need != manualSleepNeedMinutes else { return }
        manualSleepNeedMinutes = need
        preferences.set(need, forKey: Preference.sleepNeed)
        publishWidgetSnapshot()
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
            .map { night in
                let isManual = manualDays.contains(night.date)
                return AppJournalNight(
                    night: night, isManual: isManual, sources: isManual ? [] : importedSources[night.date, default: []]
                )
            }
    }

    var homeMetrics: HomeMetrics {
        HomeMetrics(
            nights: nights.map(\.night), needMinutes: sleepNeedMinutes, naps: importedNaps,
            calibration: debtCalibration, calendar: Self.localCalendar
        )
    }

    var debtMinutes: Int { homeMetrics.debtMinutes }

    var scheduleWakeMinutes: Int {
        EnergySchedule.typicalWakeMinutes(nights: nights.map(\.night), calendar: Self.localCalendar)
    }

    func updateDebtCalibration(targetMinutes: Int?) throws {
        guard canPublishWidgetSnapshot else { throw JournalError.calibrationNotReady }
        let records = nights.map(\.night)
        let calibration = targetMinutes.map {
            SleepDebtCalibration(
                targetMinutes: $0, date: .now, nights: records, needMinutes: sleepNeedMinutes,
                naps: importedNaps, calendar: Self.localCalendar
            )
        }
        do {
            try writeWidgetSnapshot(nights: records, calibration: calibration)
            debtCalibration = calibration
        } catch {
            throw JournalError.writeFailed
        }
    }

    var isHealthAvailable: Bool { health.isAvailable }

    var healthSleepSources: [HealthSleepSource] {
        let calendar = Self.localCalendar
        let now = Date.now
        guard let noon = calendar.date(bySettingHour: 12, minute: 0, second: 0, of: now),
              let cutoff = calendar.date(byAdding: .day, value: -14, to: noon)
        else { return [] }
        let groups = Dictionary(grouping: healthSamples.filter { $0.end > cutoff && $0.end <= now }) {
            HealthSleepSource.ID(
                name: $0.sourceName, bundleIdentifier: $0.sourceBundleIdentifier, productType: $0.productType
            )
        }
        return groups.compactMap { id, samples in
            samples.first.map { HealthSleepSource(id: id, kind: SleepSourceKind(sample: $0), count: samples.count) }
        }.sorted {
            ($0.id.name, $0.id.bundleIdentifier, $0.id.productType ?? "")
                < ($1.id.name, $1.id.bundleIdentifier, $1.id.productType ?? "")
        }
    }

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
            if sourceFilter == .sleepCycle {
                return "No overnight Sleep Cycle data found. Check Sleep Cycle → Profile → More → Apple Health "
                    + "(or Settings → Apple Health), then check Health → Sleep → Data Sources & Access for Sleep Cycle "
                    + "and Awaken’s Sleep access."
            }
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
    func loadSleepSourceFixtures() {
        let calendar = Self.localCalendar
        let now = Date.now
        guard let morning = calendar.date(bySettingHour: 7, minute: 0, second: 0, of: now) else { return }
        let daysBack = morning <= now ? 0 : 1

        // HealthKit assigns Awaken's identity to samples it writes.
        healthSamples = (0..<3).flatMap { offset -> [SleepSample] in
            guard let wake = calendar.date(byAdding: .day, value: -daysBack - offset, to: morning) else { return [] }
            let start = wake.addingTimeInterval(-7 * 3600)
            let watch = SleepSample(
                start: start, end: wake, stage: .asleepCore,
                sourceName: "Apple Watch", sourceBundleIdentifier: "com.apple.health", productType: "Watch7,5"
            )
            let cycle = SleepSample(
                start: start, end: wake, stage: offset == 1 ? .inBed : .asleepUnspecified,
                sourceName: "Sleep Cycle", sourceBundleIdentifier: "com.lexwarelabs.goodmorning", productType: "iPhone16,1"
            )
            switch offset {
            case 0: return [watch, cycle]
            case 1: return [cycle]
            default: return [watch]
            }
        }
        updateImportedNights()
        skipHealthOnboarding()
    }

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
            let samples = try await health.sleepSamples(endingBy: .now, calendar: Self.localCalendar)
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
        let calendar = Self.localCalendar
        let history = SleepImport.history(from: healthSamples, filter: sourceFilter, calendar: calendar)
        importedNights = history.nights
        importedSources = history.sources
        importedNaps = history.naps
        sleepNeedEstimate = SleepNeedEstimate(nights: history.nights, endingAt: .now, calendar: calendar)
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

    private var canPublishWidgetSnapshot: Bool {
        guard journalLoadError == nil, !Task.isCancelled else { return false }
        // Don't replace a prior Health summary before imported nights are available.
        return !hasRequestedHealthAccess || checkedHealthThisLaunch || (lastSync == nil && !isSyncing)
    }

    private func publishWidgetSnapshot() {
        guard canPublishWidgetSnapshot else { return }
        try? writeWidgetSnapshot(nights: nights.map(\.night), calibration: debtCalibration)
    }

    private func writeWidgetSnapshot(nights: [SleepNight], calibration: SleepDebtCalibration?) throws {
        let snapshot = WidgetSnapshot(
            nights: nights, needMinutes: sleepNeedMinutes, naps: importedNaps, calibration: calibration,
            calendar: Self.localCalendar
        )
        if try snapshotStore.write(snapshot), reloadsWidgets {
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
    case calibrationNotReady

    var errorDescription: String? {
        switch self {
        case .invalidWakeDate: "Choose a wake date that isn’t in the future."
        case .invalidTimes: "Bedtime and wake time must be different."
        case .readFailed: "Your sleep journal couldn’t be opened. Unlock your device and try again."
        case .writeFailed: "Your change couldn’t be saved. Please try again."
        case .calibrationNotReady: "Sync your sleep data before changing calibration."
        }
    }
}
