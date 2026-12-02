import AwakenCore
import Foundation
import HealthKit

@MainActor
final class HealthSleepStore {
    private let store: HKHealthStore?

    init() {
        store = HKHealthStore.isHealthDataAvailable() ? HKHealthStore() : nil
    }

    var isAvailable: Bool { store != nil }

    func requestReadAccess() async throws {
        try await requestAuthorization(toShare: [], read: [HKCategoryType(.sleepAnalysis)])
    }

    func sleepSamples(endingBy now: Date, calendar: Calendar) async throws -> [SleepSample] {
        let start = calendar.date(
            byAdding: .day, value: -SleepNeedEstimate.historyDays, to: calendar.startOfDay(for: now)
        )
        let predicate = HKQuery.predicateForSamples(withStart: start, end: now, options: .strictEndDate)
        return try await query(matching: predicate) { samples in
            samples.compactMap(SleepSample.init)
        }
    }

    private func requestAuthorization(toShare: Set<HKSampleType>, read: Set<HKObjectType>) async throws {
        guard let store else { throw HealthSleepError.unavailable }
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
            store.requestAuthorization(toShare: toShare, read: read) { success, error in
                if let error {
                    continuation.resume(throwing: error)
                } else if success {
                    continuation.resume()
                } else {
                    continuation.resume(throwing: HealthSleepError.authorizationIncomplete)
                }
            }
        }
    }

    private func query<Result: Sendable>(
        matching predicate: NSPredicate,
        transform: @escaping @Sendable ([HKCategorySample]) -> Result
    ) async throws -> Result {
        guard let store else { throw HealthSleepError.unavailable }
        return try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(
                sampleType: HKCategoryType(.sleepAnalysis),
                predicate: predicate,
                limit: HKObjectQueryNoLimit,
                sortDescriptors: nil
            ) { _, samples, error in
                if let error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume(returning: transform(samples as? [HKCategorySample] ?? []))
                }
            }
            store.execute(query)
        }
    }

    #if DEBUG && targetEnvironment(simulator)
    func loadSampleData(calendar: Calendar, now: Date) async throws {
        guard let store else { throw HealthSleepError.unavailable }
        let sleepType = HKCategoryType(.sleepAnalysis)
        try await requestAuthorization(toShare: [sleepType], read: [])
        guard store.authorizationStatus(for: sleepType) == .sharingAuthorized else {
            throw HealthSleepError.sampleWriteNotAllowed
        }

        let syncIdentifierKey = HKMetadataKeySyncIdentifier
        let ownSamples = HKQuery.predicateForObjects(from: HKSource.default())
        let existingIDs = try await query(matching: ownSamples) { samples in
            Set(samples.compactMap { $0.metadata?[syncIdentifierKey] as? String })
        }
        try Task.checkCancellation()
        let missing = Self.demoSamples(calendar: calendar, now: now).filter {
            guard let id = $0.metadata?[syncIdentifierKey] as? String else { return false }
            return !existingIDs.contains(id)
        }
        guard !missing.isEmpty else { return }
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, any Error>) in
            store.save(missing) { success, error in
                if let error {
                    continuation.resume(throwing: error)
                } else if success {
                    continuation.resume()
                } else {
                    continuation.resume(throwing: HealthSleepError.sampleWriteFailed)
                }
            }
        }
    }

    private static func demoSamples(calendar: Calendar, now: Date) -> [HKCategorySample] {
        let totals = [420, 420, 360, 480, 540, 330, 450, 480, 360, 420, 480, 390, 420, 420]
        let today = calendar.startOfDay(for: now)
        guard let todayWake = calendar.date(bySettingHour: 7, minute: 0, second: 0, of: today),
              let lastDay = calendar.date(byAdding: .day, value: todayWake <= now ? 0 : -1, to: today)
        else { return [] }

        let stages: [(HKCategoryValueSleepAnalysis, Int)] = [
            (.asleepCore, 12), (.asleepDeep, 9), (.asleepCore, 5), (.asleepREM, 4),
            (.asleepCore, 12), (.asleepDeep, 7), (.asleepCore, 5), (.asleepREM, 8),
            (.asleepCore, 12), (.asleepDeep, 3), (.asleepREM, 9), (.asleepCore, 5), (.asleepREM, 9)
        ]
        let sleepType = HKCategoryType(.sleepAnalysis)
        let syncIdentifierKey = HKMetadataKeySyncIdentifier
        let syncVersionKey = HKMetadataKeySyncVersion
        let userEnteredKey = HKMetadataKeyWasUserEntered

        return totals.enumerated().flatMap { index, minutes -> [HKCategorySample] in
            guard let day = calendar.date(byAdding: .day, value: index - totals.count + 1, to: lastDay),
                  let wake = calendar.date(bySettingHour: 7, minute: 0, second: 0, of: day)
            else { return [] }

            let components = calendar.dateComponents([.year, .month, .day], from: day)
            let key = "awaken.demo.sleep.v1.\(components.year ?? 0)-\(components.month ?? 0)-\(components.day ?? 0)"
            let start = wake.addingTimeInterval(-Double((minutes + 11) * 60))
            func sample(
                _ stage: HKCategoryValueSleepAnalysis, _ start: Date, _ end: Date, id: String
            ) -> HKCategorySample {
                HKCategorySample(
                    type: sleepType, value: stage.rawValue, start: start, end: end,
                    metadata: [
                        syncIdentifierKey: "\(key).\(id)",
                        syncVersionKey: NSNumber(value: 1),
                        userEnteredKey: true
                    ]
                )
            }

            var output = [sample(.inBed, start.addingTimeInterval(-15 * 60), wake, id: "bed")]
            var cursor = start
            var remaining = minutes
            for (stageIndex, piece) in stages.enumerated() {
                if stageIndex == 4 || stageIndex == 8 {
                    let end = cursor.addingTimeInterval(stageIndex == 4 ? 4 * 60 : 7 * 60)
                    output.append(sample(.awake, cursor, end, id: "awake.\(stageIndex)"))
                    cursor = end
                }
                let duration = stageIndex == stages.count - 1 ? remaining : (minutes * piece.1 / 100)
                remaining -= duration
                let end = cursor.addingTimeInterval(Double(duration * 60))
                output.append(sample(piece.0, cursor, end, id: "stage.\(stageIndex)"))
                cursor = end
            }
            return output
        }
    }
    #endif
}

private extension SleepSample {
    nonisolated init?(_ sample: HKCategorySample) {
        let stage: SleepStage
        switch sample.value {
        case HKCategoryValueSleepAnalysis.inBed.rawValue: stage = .inBed
        case HKCategoryValueSleepAnalysis.awake.rawValue: stage = .awake
        case HKCategoryValueSleepAnalysis.asleepUnspecified.rawValue: stage = .asleepUnspecified
        case HKCategoryValueSleepAnalysis.asleepCore.rawValue: stage = .asleepCore
        case HKCategoryValueSleepAnalysis.asleepDeep.rawValue: stage = .asleepDeep
        case HKCategoryValueSleepAnalysis.asleepREM.rawValue: stage = .asleepREM
        default: return nil
        }
        let revision = sample.sourceRevision
        self.init(
            start: sample.startDate,
            end: sample.endDate,
            stage: stage,
            sourceName: revision.source.name,
            sourceBundleIdentifier: revision.source.bundleIdentifier,
            productType: revision.productType
        )
    }
}

private enum HealthSleepError: LocalizedError {
    case unavailable
    case authorizationIncomplete
    #if DEBUG && targetEnvironment(simulator)
    case sampleWriteNotAllowed
    case sampleWriteFailed
    #endif

    var errorDescription: String? {
        switch self {
        case .unavailable: "Apple Health isn’t available on this device."
        case .authorizationIncomplete: "Apple Health couldn’t finish the permission request."
        #if DEBUG && targetEnvironment(simulator)
        case .sampleWriteNotAllowed: "Allow Awaken to write Sleep data in the Health app to load samples."
        case .sampleWriteFailed: "Apple Health couldn’t save the sample sleep data."
        #endif
        }
    }
}
