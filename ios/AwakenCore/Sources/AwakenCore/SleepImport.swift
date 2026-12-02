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

public enum SleepSourceKind: Hashable, Sendable {
    case appleWatch
    case sleepCycle
    case iPhone
    case other(String)

    public init(sample: SleepSample) {
        let name = sample.sourceName.lowercased()
        let product = sample.productType?.lowercased()
        if sample.sourceBundleIdentifier.lowercased().hasPrefix("com.lexwarelabs")
            || name == "sleep cycle" || name.hasPrefix("sleep cycle ") {
            self = .sleepCycle
        } else if product?.hasPrefix("watch") == true || name.contains("apple watch") {
            self = .appleWatch
        } else if product?.hasPrefix("iphone") == true {
            self = .iPhone
        } else {
            self = .other(sample.sourceName)
        }
    }

    public var title: String {
        switch self {
        case .appleWatch: "Apple Watch"
        case .sleepCycle: "Sleep Cycle"
        case .iPhone: "iPhone"
        case .other(let name): name.isEmpty ? "Unknown source" : name
        }
    }

    fileprivate var sortPriority: Int {
        switch self {
        case .appleWatch: 0
        case .sleepCycle: 1
        case .iPhone: 2
        case .other: 3
        }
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
        switch self {
        case .all: true
        case .appleWatch: SleepSourceKind(sample: sample) == .appleWatch
        case .sleepCycle: SleepSourceKind(sample: sample) == .sleepCycle
        }
    }
}

public enum SleepImport {
    public static let minimumSessionMinutes = 90
    private static let maximumGap: TimeInterval = 90 * 60

    public struct History: Sendable {
        public let nights: [SleepNight]
        public let sources: [Date: [SleepSourceKind]]
        public let naps: [Date: Int]
    }

    public static func nights(
        from samples: [SleepSample],
        filter: SleepSourceFilter = .all,
        calendar: Calendar = .current
    ) -> [SleepNight] {
        history(from: samples, filter: filter, calendar: calendar).nights
    }

    public static func sources(
        from samples: [SleepSample],
        filter: SleepSourceFilter = .all,
        calendar: Calendar = .current
    ) -> [Date: [SleepSourceKind]] {
        history(from: samples, filter: filter, calendar: calendar).sources
    }

    public static func history(
        from samples: [SleepSample],
        filter: SleepSourceFilter = .all,
        calendar: Calendar = .current
    ) -> History {
        let selected = samples.filter { $0.start < $0.end && filter.includes($0) }
        let wakeBySource = Dictionary(grouping: selected.filter { $0.stage == .awake }, by: Source.init)
            .mapValues { union($0.map { Interval(start: $0.start, end: $0.end) }) }
        let asleep = selected.filter { $0.stage.isAsleep }.flatMap { sample in
            subtract(wakeBySource[Source(sample), default: []], from: Interval(start: sample.start, end: sample.end))
                .map { (interval: $0, source: SleepSourceKind(sample: sample)) }
        }.sorted { $0.interval.start < $1.interval.start }
        let sessions = sessions(in: union(asleep.map(\.interval)))
        var nightSessions: [Date: [Session]] = [:]
        var napSeconds: [Date: TimeInterval] = [:]
        var sources: [Date: Set<SleepSourceKind>] = [:]
        var sampleIndex = asleep.startIndex
        for session in sessions {
            let startMinute = SleepMath.minutesSinceMidnight(session.start, calendar: calendar)
            let endMinute = SleepMath.minutesSinceMidnight(session.end, calendar: calendar)
            let wakeDay = calendar.startOfDay(for: session.end)
            let isAfternoonNap = calendar.isDate(session.start, inSameDayAs: session.end)
                && startMinute >= 12 * 60 && endMinute <= 20 * 60 && session.seconds < 3 * 3600
            if session.seconds < TimeInterval(minimumSessionMinutes * 60) || isAfternoonNap {
                napSeconds[wakeDay, default: 0] += session.seconds
                continue
            }

            let day = journalDay(for: session.end, calendar: calendar)
            nightSessions[day, default: []].append(session)
            while sampleIndex < asleep.endIndex, asleep[sampleIndex].interval.start < session.end {
                let sample = asleep[sampleIndex]
                if sample.interval.end > session.start {
                    sources[day, default: []].insert(sample.source)
                }
                sampleIndex += 1
            }
        }
        let nights = nightSessions.compactMap { day, sessions -> SleepNight? in
            guard let start = sessions.first?.start, let end = sessions.last?.end else { return nil }
            let seconds = sessions.reduce(0) { $0 + $1.seconds }
            return SleepNight(date: day, bedtime: start, wakeTime: end, sleptMinutes: Int((seconds / 60).rounded()))
        }
        return History(
            nights: SleepMath.recentNights(nights),
            sources: sources.mapValues { $0.sorted { ($0.sortPriority, $0.title) < ($1.sortPriority, $1.title) } },
            naps: napSeconds.mapValues { Int(($0 / 60).rounded()) }.filter { $0.value > 0 }
        )
    }

    private struct Source: Hashable {
        let name: String
        let bundle: String
        let product: String?

        init(_ sample: SleepSample) {
            name = sample.sourceName
            bundle = sample.sourceBundleIdentifier
            product = sample.productType
        }
    }

    private static func subtract(_ awake: [Interval], from interval: Interval) -> [Interval] {
        var low = awake.startIndex
        var high = awake.endIndex
        while low < high {
            let midpoint = (low + high) / 2
            if awake[midpoint].end <= interval.start { low = midpoint + 1 } else { high = midpoint }
        }
        var start = interval.start
        var result: [Interval] = []
        for gap in awake[low...] {
            if gap.start >= interval.end { break }
            if gap.start > start { result.append(Interval(start: start, end: gap.start)) }
            start = max(start, gap.end)
            if start >= interval.end { return result }
        }
        result.append(Interval(start: start, end: interval.end))
        return result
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

    private static func union(_ intervals: [Interval]) -> [Interval] {
        var result: [Interval] = []
        for interval in intervals.sorted(by: { $0.start < $1.start }) {
            if let last = result.last, interval.start <= last.end {
                result[result.count - 1].end = max(interval.end, last.end)
            } else {
                result.append(interval)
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

    // Wakes at or after local noon belong to the next journal day.
    private static func journalDay(for wake: Date, calendar: Calendar) -> Date {
        let day = calendar.startOfDay(for: wake)
        guard SleepMath.minutesSinceMidnight(wake, calendar: calendar) >= 12 * 60,
              let nextDay = calendar.date(byAdding: .day, value: 1, to: day)
        else { return day }
        return calendar.startOfDay(for: nextDay)
    }
}
