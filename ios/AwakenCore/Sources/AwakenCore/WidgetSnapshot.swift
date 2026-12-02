import Foundation

public struct WidgetSnapshot: Codable, Equatable, Sendable {
    public let nightCount: Int
    public let debtMinutes: Int
    public let schedule: EnergySchedule

    public var wakeMinutes: Int { schedule.wakeMinutes }
    public var needMinutes: Int { schedule.needMinutes }

    public init(
        nights: [SleepNight],
        needMinutes: Int = SleepMath.defaultNeedMinutes,
        wakeMinutes: Int? = nil,
        calendar: Calendar = .current
    ) {
        let need = min(max(needMinutes, SleepMath.minNeedMinutes), SleepMath.maxNeedMinutes)
        let latestWake = nights.max { $0.date < $1.date }.map {
            SleepMath.minutesSinceMidnight($0.wakeTime, calendar: calendar)
        }
        self.init(
            nightCount: nights.count,
            debtMinutes: SleepMath.sleepDebt(nights, needMinutes: need),
            schedule: EnergySchedule(
                wakeMinutes: wakeMinutes ?? latestWake ?? SleepMath.defaultWakeMinutes,
                needMinutes: need
            )
        )
    }

    private init(nightCount: Int, debtMinutes: Int, schedule: EnergySchedule) {
        self.nightCount = nightCount
        self.debtMinutes = debtMinutes
        self.schedule = schedule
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
            caffeineCutoff: clock.nextOccurrence(of: schedule.caffeineCutoff, at: date),
            bedtime: clock.nextOccurrence(of: schedule.bedtime, at: date)
        )
    }
}

public struct WidgetEnergyWindow: Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case grogginess, morningPeak, afternoonDip, eveningPeak, windDown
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
        }
    }
}

public struct WidgetRhythm: Equatable, Sendable {
    public let current: WidgetEnergyWindow?
    public let upcoming: [WidgetEnergyWindow]
    public let caffeineCutoff: Date
    public let bedtime: Date
}

public struct WidgetTimeline: Equatable, Sendable {
    public let dates: [Date]
    public let refreshDate: Date

    public init(snapshot: WidgetSnapshot, now: Date, calendar: Calendar = .current) {
        let clock = WidgetClock(date: now, calendar: calendar)
        let schedule = snapshot.schedule
        let nextWake = clock.nextOccurrence(of: schedule.wakeMinutes, at: now)
        refreshDate = min(clock.nextDay, nextWake)
        guard snapshot.nightCount > 0 else {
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
