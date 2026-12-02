import Foundation

public struct WidgetSnapshot: Codable, Equatable, Sendable {
    public let nightCount: Int
    public let debtMinutes: Int
    public let schedule: EnergySchedule
    public let debtCalibration: SleepDebtCalibration?

    public var wakeMinutes: Int { schedule.wakeMinutes }
    public var needMinutes: Int { schedule.needMinutes }

    public init(
        nights: [SleepNight],
        needMinutes: Int = SleepMath.defaultNeedMinutes,
        wakeMinutes: Int? = nil,
        naps: [Date: Int] = [:],
        calibration: SleepDebtCalibration? = nil,
        calendar: Calendar = .current
    ) {
        let need = min(max(needMinutes, SleepMath.minNeedMinutes), SleepMath.maxNeedMinutes)
        self.init(
            nightCount: nights.count,
            debtMinutes: SleepMath.weightedSleepDebt(
                nights, needMinutes: need, naps: naps, calibration: calibration, calendar: calendar
            ),
            schedule: EnergySchedule(
                wakeMinutes: wakeMinutes ?? EnergySchedule.typicalWakeMinutes(nights: nights, calendar: calendar),
                needMinutes: need
            ),
            debtCalibration: calibration
        )
    }

    private init(
        nightCount: Int, debtMinutes: Int, schedule: EnergySchedule, debtCalibration: SleepDebtCalibration? = nil
    ) {
        self.nightCount = nightCount
        self.debtMinutes = debtMinutes
        self.schedule = schedule
        self.debtCalibration = debtCalibration
    }

    public static let sample = Self(
        nightCount: 14,
        debtMinutes: 275,
        schedule: EnergySchedule(wakeMinutes: SleepMath.defaultWakeMinutes)
    )

    public func rhythm(at date: Date, calendar: Calendar = .current) -> WidgetRhythm {
        let clock = WidgetClock(date: date, calendar: calendar)
        let windows = clock.windows(for: schedule)
        return WidgetRhythm(
            current: windows.last { $0.start <= date && date < $0.end },
            upcoming: Array(windows.lazy.filter { $0.start > date }.prefix(2)),
            nextWake: clock.nextOccurrence(of: schedule.wakeMinutes, at: date),
            caffeineCutoff: clock.nextOccurrence(of: schedule.caffeineCutoff, at: date),
            bedtime: clock.nextOccurrence(of: schedule.bedtime, at: date)
        )
    }
}

public struct WidgetEnergyWindow: Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case grogginess, morningPeak, afternoonDip, eveningPeak, windDown, melatonin
    }

    public let kind: Kind
    public let start: Date
    public let end: Date

    public var name: String {
        switch kind {
        case .grogginess: "Grogginess"
        case .morningPeak: "Morning peak"
        case .afternoonDip: "Afternoon dip"
        case .eveningPeak: "Evening peak"
        case .windDown: "Wind-down"
        case .melatonin: "Melatonin window"
        }
    }
}

public struct WidgetRhythm: Equatable, Sendable {
    public let current: WidgetEnergyWindow?
    public let upcoming: [WidgetEnergyWindow]
    public let nextWake: Date
    public let caffeineCutoff: Date
    public let bedtime: Date
}

public struct WidgetEnergyAxis: Sendable {
    public struct Band: Sendable {
        public let kind: WidgetEnergyWindow.Kind
        public let offsets: EnergySchedule.Window

        public var midpoint: Int { (offsets.startMinute + offsets.endMinute) / 2 }
    }

    // The day starts at 3 a.m. on the display, independent of the user's wake time.
    private static let start = 3 * 60
    private static let phases = EnergySchedule.Offsets(needMinutes: SleepMath.defaultNeedMinutes)

    public static let bands = [
        Band(kind: .morningPeak, offsets: phases.morningPeak),
        Band(kind: .afternoonDip, offsets: phases.afternoonDip),
        Band(kind: .eveningPeak, offsets: phases.eveningPeak),
    ]

    public let wakeMinutes: Int

    public init(wakeMinutes: Int) {
        self.wakeMinutes = SleepMath.wrapTime(wakeMinutes)
    }

    public func position(clockMinute: Int) -> Int {
        SleepMath.wrapTime(clockMinute - Self.start)
    }

    public func position(afterWake minutes: Int) -> Int {
        position(clockMinute: wakeMinutes + minutes)
    }

    public func labelPositions(minimumGap: Int) -> [Int] {
        let anchors = Self.bands.map { position(afterWake: $0.midpoint) }
        let order = anchors.indices.sorted { anchors[$0] < anchors[$1] }
        let gap = min(max(0, minimumGap), SleepMath.dayMinutes / (anchors.count - 1))
        var labels = anchors
        var next = SleepMath.dayMinutes
        for index in order.reversed() {
            labels[index] = min(anchors[index], next)
            next = labels[index] - gap
        }
        var previous = 0
        for index in order {
            labels[index] = max(labels[index], previous)
            previous = labels[index] + gap
        }
        return labels
    }

    public func wakeOffset(at position: Int) -> Int {
        SleepMath.wrapTime(Self.start + position - wakeMinutes)
    }
}

public struct WidgetTimeline: Equatable, Sendable {
    public let dates: [Date]
    public let refreshDate: Date

    public init(snapshot: WidgetSnapshot, now: Date, calendar: Calendar = .current) {
        let clock = WidgetClock(date: now, calendar: calendar)
        let schedule = snapshot.schedule
        let nextWake = clock.nextOccurrence(of: schedule.wakeMinutes, at: now)
        refreshDate = min(clock.nextDay, nextWake)
        guard snapshot.nightCount > 0 || snapshot.debtCalibration != nil else {
            dates = [now]
            return
        }

        var transitions = clock.windows(for: schedule).flatMap { [$0.start, $0.end] }
        transitions += [
            schedule.morningLight.startMinute, schedule.morningLight.endMinute,
            schedule.caffeineCutoff, schedule.bedtime,
        ].map { clock.time($0, on: clock.day) }
        // Keep the chart's now marker moving between phase boundaries.
        transitions += stride(from: 60, to: SleepMath.dayMinutes, by: 60).map {
            clock.time($0, on: clock.day)
        }
        dates = [now] + Set(transitions.filter { now < $0 && $0 < clock.nextDay }).sorted()
    }
}

private struct WidgetClock {
    let calendar: Calendar
    let day: Date
    let nextDay: Date

    init(date: Date, calendar: Calendar) {
        self.calendar = calendar
        let interval = calendar.dateInterval(of: .day, for: date)
        day = interval?.start ?? calendar.startOfDay(for: date)
        nextDay = interval?.end ?? calendar.date(byAdding: .day, value: 1, to: day) ?? day
    }

    func time(_ minute: Int, on day: Date) -> Date {
        let minute = SleepMath.wrapTime(minute)
        // Resolve skipped clock times at the transition, and use the first repeated time.
        return calendar.date(
            bySettingHour: minute / 60, minute: minute % 60, second: 0,
            of: day, matchingPolicy: .nextTime, repeatedTimePolicy: .first
        ) ?? day
    }

    func nextOccurrence(of minute: Int, at date: Date) -> Date {
        let today = time(minute, on: day)
        return today > date ? today : time(minute, on: nextDay)
    }

    func windows(for schedule: EnergySchedule) -> [WidgetEnergyWindow] {
        let phases: [(WidgetEnergyWindow.Kind, EnergySchedule.Window)] = [
            (.grogginess, schedule.grogginess),
            (.morningPeak, schedule.morningPeak),
            (.afternoonDip, schedule.afternoonDip),
            (.eveningPeak, schedule.eveningPeak),
            (.windDown, schedule.windDown),
            (.melatonin, schedule.melatonin),
        ]
        let previousDay = calendar.date(byAdding: .day, value: -1, to: day) ?? day
        return [calendar.startOfDay(for: previousDay), day, nextDay].flatMap { startDay in
            phases.compactMap { kind, window -> WidgetEnergyWindow? in
                let endDay = window.endMinute < window.startMinute
                    ? calendar.dateInterval(of: .day, for: startDay)?.end ?? startDay
                    : startDay
                let start = time(window.startMinute, on: startDay)
                let end = time(window.endMinute, on: endDay)
                guard end > start else { return nil }
                return WidgetEnergyWindow(kind: kind, start: start, end: end)
            }
        }.sorted { $0.start < $1.start }
    }
}
