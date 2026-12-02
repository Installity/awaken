import Foundation

public struct SleepNight: Codable, Equatable, Identifiable, Sendable {
    /// Start of the journal day, which may differ from the wake time's calendar day.
    public let date: Date
    public let bedtime: Date
    public let wakeTime: Date
    public let sleptMinutes: Int

    public var id: Date { date }

    public init(date: Date, bedtime: Date, wakeTime: Date, sleptMinutes: Int) {
        self.date = date
        self.bedtime = bedtime
        self.wakeTime = wakeTime
        self.sleptMinutes = sleptMinutes
    }

    /// The date supplies the wake day; the two time pickers supply local clock times.
    public static func manual(
        date: Date,
        bedtime: Date,
        wakeTime: Date,
        calendar: Calendar = .current
    ) -> SleepNight {
        let wakeDay = calendar.startOfDay(for: date)
        let bedMinutes = SleepMath.minutesSinceMidnight(bedtime, calendar: calendar)
        let wakeMinutes = SleepMath.minutesSinceMidnight(wakeTime, calendar: calendar)
        let bedDay = bedMinutes > wakeMinutes
            ? calendar.date(byAdding: .day, value: -1, to: wakeDay) ?? wakeDay
            : wakeDay

        func time(on day: Date, minutes: Int) -> Date {
            calendar.date(
                bySettingHour: minutes / 60,
                minute: minutes % 60,
                second: 0,
                of: day,
                matchingPolicy: .nextTimePreservingSmallerComponents
            ) ?? day
        }

        return SleepNight(
            date: wakeDay,
            bedtime: time(on: bedDay, minutes: bedMinutes),
            wakeTime: time(on: wakeDay, minutes: wakeMinutes),
            sleptMinutes: SleepMath.sleepDuration(bedtimeMinutes: bedMinutes, wakeMinutes: wakeMinutes)
        )
    }

    /// A manual record is authoritative for its journal day.
    public static func merged(
        imported: [SleepNight],
        manual: [SleepNight],
        calendar: Calendar = .current
    ) -> [SleepNight] {
        var byDay: [Date: SleepNight] = [:]
        for night in imported + manual {
            let day = calendar.startOfDay(for: night.date)
            byDay[day] = SleepNight(
                date: day, bedtime: night.bedtime, wakeTime: night.wakeTime, sleptMinutes: night.sleptMinutes
            )
        }
        return SleepMath.recentNights(Array(byDay.values))
    }
}

public enum SleepMath {
    public static let dayMinutes = 24 * 60
    public static let defaultNeedMinutes = 8 * 60
    public static let minNeedMinutes = 4 * 60
    public static let maxNeedMinutes = 14 * 60
    public static let defaultWakeMinutes = 7 * 60
    public static let debtNights = 14

    public static func minutesSinceMidnight(_ date: Date, calendar: Calendar = .current) -> Int {
        let components = calendar.dateComponents([.hour, .minute], from: date)
        return (components.hour ?? 0) * 60 + (components.minute ?? 0)
    }

    public static func wrapTime(_ minutes: Int) -> Int {
        ((minutes % dayMinutes) + dayMinutes) % dayMinutes
    }

    public static func formatTime(_ minutes: Int) -> String {
        let wrapped = wrapTime(minutes)
        return [wrapped / 60, wrapped % 60].map { $0 < 10 ? "0\($0)" : "\($0)" }.joined(separator: ":")
    }

    public static func formatDuration(_ minutes: Int) -> String {
        "\(minutes / 60)h \(minutes % 60)m"
    }

    public static func sleepDuration(bedtimeMinutes: Int, wakeMinutes: Int) -> Int {
        wrapTime(wrapTime(wakeMinutes) - wrapTime(bedtimeMinutes))
    }

    public static func recentNights(_ nights: [SleepNight]) -> [SleepNight] {
        nights.sorted { $0.date > $1.date }
    }

    public static func sleepDebt(_ nights: [SleepNight], needMinutes: Int = defaultNeedMinutes) -> Int {
        let balance = recentNights(nights).prefix(debtNights).reduce(0) {
            $0 + needMinutes - $1.sleptMinutes
        }
        return max(0, balance)
    }
}
