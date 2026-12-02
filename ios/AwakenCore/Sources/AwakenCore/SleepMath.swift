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

public struct SleepDebtCalibration: Codable, Equatable, Sendable {
    public let targetMinutes: Int
    public let date: Date
    public let computedMinutes: Int
    private let throughNightDate: Date

    public init(
        targetMinutes: Int, date: Date, nights: [SleepNight],
        needMinutes: Int = SleepMath.defaultNeedMinutes, naps: [Date: Int] = [:], calendar: Calendar = .current
    ) {
        self.targetMinutes = max(0, targetMinutes)
        self.date = date
        computedMinutes = SleepMath.weightedSleepDebt(nights, needMinutes: needMinutes, naps: naps, calendar: calendar)
        throughNightDate = max(calendar.startOfDay(for: date), nights.map(\.date).max() ?? .distantPast)
    }

    public func effectiveOffset(for nights: [SleepNight]) -> Int {
        let remaining = remainingSlots(in: nights)
        let offset = targetMinutes - computedMinutes
        return Int((Double(offset) * Double(remaining) / Double(SleepMath.debtNights)).rounded())
    }

    public func isActive(for nights: [SleepNight]) -> Bool {
        remainingSlots(in: nights) > 0
    }

    private func remainingSlots(in nights: [SleepNight]) -> Int {
        // Empty slots also belong to the baseline so sparse histories start at the exact target.
        let newer = nights.lazy.filter { $0.date > throughNightDate }.prefix(SleepMath.debtNights).count
        return SleepMath.debtNights - newer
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

    // Flat debt retained for parity with the web model.
    public static func sleepDebt(_ nights: [SleepNight], needMinutes: Int = defaultNeedMinutes) -> Int {
        let balance = recentNights(nights).prefix(debtNights).reduce(0) {
            $0 + needMinutes - $1.sleptMinutes
        }
        return max(0, balance)
    }

    private static let debtWeights: [Double] = {
        let weights = (0..<debtNights).map { pow(0.87, Double($0)) }
        let scale = Double(debtNights) / weights.reduce(0, +)
        return weights.map { $0 * scale }
    }()

    public static func weightedSleepDebt(
        _ nights: [SleepNight], needMinutes: Int = defaultNeedMinutes, naps: [Date: Int] = [:],
        calibration: SleepDebtCalibration? = nil, calendar: Calendar = .current
    ) -> Int {
        var balances: [Date: Int] = [:]
        for (date, minutes) in naps {
            balances[calendar.startOfDay(for: date), default: 0] -= minutes
        }
        for night in nights {
            balances[calendar.startOfDay(for: night.date), default: 0] += needMinutes - night.sleptMinutes
        }
        let computed: Int
        if let latest = balances.keys.max() {
            let balance = debtWeights.enumerated().reduce(0.0) { sum, entry in
                let (age, weight) = entry
                guard let day = calendar.date(byAdding: .day, value: -age, to: latest) else { return sum }
                return sum + weight * Double(balances[calendar.startOfDay(for: day), default: 0])
            }
            computed = max(0, Int(balance.rounded()))
        } else {
            computed = 0
        }
        return max(0, computed + (calibration?.effectiveOffset(for: nights) ?? 0))
    }
}
