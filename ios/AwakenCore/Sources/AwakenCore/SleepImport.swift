import Foundation

public enum SleepStage: Sendable {
    case inBed
    case awake
    case asleepCore
    case asleepDeep
    case asleepREM
    case asleepUnspecified

    fileprivate var isAsleep: Bool {
        switch self {
        case .asleepCore, .asleepDeep, .asleepREM, .asleepUnspecified: true
        case .inBed, .awake: false
        }
    }
}

public struct SleepSample: Sendable {
    public let start: Date
    public let end: Date
    public let stage: SleepStage
    public let sourceName: String
    public let sourceBundleIdentifier: String
    public let productType: String?

    public init(
        start: Date,
        end: Date,
        stage: SleepStage,
        sourceName: String,
        sourceBundleIdentifier: String,
        productType: String? = nil
    ) {
        self.start = start
        self.end = end
        self.stage = stage
        self.sourceName = sourceName
        self.sourceBundleIdentifier = sourceBundleIdentifier
        self.productType = productType
    }
}

public enum SleepSourceFilter: String, CaseIterable, Codable, Identifiable, Sendable {
    case all
    case appleWatch
    case sleepCycle

    public var id: Self { self }

    public var title: String {
        switch self {
        case .all: "All sources"
        case .appleWatch: "Apple Watch"
        case .sleepCycle: "Sleep Cycle"
        }
    }

    public func includes(_ sample: SleepSample) -> Bool {
        let name = sample.sourceName.lowercased()
        let isSleepCycle = sample.sourceBundleIdentifier.lowercased().hasPrefix("com.lexwarelabs")
            || name == "sleep cycle" || name.hasPrefix("sleep cycle ")
        switch self {
        case .all:
            return true
        case .appleWatch:
            return !isSleepCycle && (
                sample.productType?.lowercased().hasPrefix("watch") == true || name.contains("apple watch")
            )
        case .sleepCycle:
            return isSleepCycle
        }
    }
}

public enum SleepImport {
    public static let minimumSessionMinutes = 90
    private static let maximumGap: TimeInterval = 90 * 60

    /// Wake times in [previous local noon, current local noon) belong to the current journal day.
    public static func nights(
        from samples: [SleepSample],
        filter: SleepSourceFilter = .all,
        calendar: Calendar = .current
    ) -> [SleepNight] {
        let selected = samples.filter { $0.start < $0.end && filter.includes($0) }
        let asleep = union(selected.filter { $0.stage.isAsleep })
        let inBed = union(selected.filter { $0.stage == .inBed })

        let asleepSessions = sessions(in: asleep)
        let asleepByDay = Dictionary(grouping: asleepSessions) { journalDay(for: $0.end, calendar: calendar) }

        // An in-bed record can end past noon while its matching sleep ends before noon.
        // Both lists are chronological, so intervals already passed cannot overlap a later session.
        var asleepIndex = asleep.startIndex
        let fallbackSessions = sessions(in: inBed).filter { session in
            guard asleepByDay[journalDay(for: session.end, calendar: calendar)] == nil else { return false }
            while asleepIndex < asleep.endIndex, asleep[asleepIndex].end <= session.start {
                asleepIndex += 1
            }
            return asleepIndex == asleep.endIndex || asleep[asleepIndex].start >= session.end
        }
        let byDay = Dictionary(grouping: asleepSessions + fallbackSessions) {
            journalDay(for: $0.end, calendar: calendar)
        }

        let nights = byDay.compactMap { day, candidates -> SleepNight? in
            let overnight = candidates.filter { $0.seconds >= TimeInterval(minimumSessionMinutes * 60) }
            guard let start = overnight.map(\.start).min(), let end = overnight.map(\.end).max() else {
                return nil
            }
            let seconds = overnight.reduce(0) { $0 + $1.seconds }
            return SleepNight(
                date: day, bedtime: start, wakeTime: end, sleptMinutes: Int((seconds / 60).rounded())
            )
        }
        return SleepMath.recentNights(nights)
    }

    private struct Interval {
        let start: Date
        var end: Date

        var seconds: TimeInterval { end.timeIntervalSince(start) }
    }

    private struct Session {
        let start: Date
        var end: Date
        var seconds: TimeInterval
    }

    private static func union(_ samples: [SleepSample]) -> [Interval] {
        var result: [Interval] = []
        for sample in samples.sorted(by: { $0.start < $1.start }) {
            if let last = result.last, sample.start <= last.end {
                result[result.count - 1].end = max(sample.end, last.end)
            } else {
                result.append(Interval(start: sample.start, end: sample.end))
            }
        }
        return result
    }

    private static func sessions(in intervals: [Interval]) -> [Session] {
        var result: [Session] = []
        for interval in intervals {
            // Group stage fragments before assigning the last wake to a day; gaps do not count as sleep.
            if let last = result.last, interval.start.timeIntervalSince(last.end) <= maximumGap {
                result[result.count - 1].end = interval.end
                result[result.count - 1].seconds += interval.seconds
            } else {
                result.append(Session(start: interval.start, end: interval.end, seconds: interval.seconds))
            }
        }
        return result
    }

    private static func journalDay(for wake: Date, calendar: Calendar) -> Date {
        let day = calendar.startOfDay(for: wake)
        guard SleepMath.minutesSinceMidnight(wake, calendar: calendar) >= 12 * 60,
              let nextDay = calendar.date(byAdding: .day, value: 1, to: day)
        else { return day }
        return calendar.startOfDay(for: nextDay)
    }
}
