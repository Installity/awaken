import Foundation

public struct SleepNeedEstimate: Equatable, Sendable {
    public static let historyDays = 365
    public static let minimumMinutes = 5 * 60
    public static let maximumMinutes = 11 * 60 + 30

    public let minutes: Int
    public let isFallback: Bool

    public init(nights: [SleepNight], endingAt date: Date, calendar: Calendar = .current) {
        let end = calendar.startOfDay(for: date)
        let start = calendar.date(byAdding: .day, value: 1 - Self.historyDays, to: end) ?? end
        var byDay: [Date: Int] = [:]
        for night in nights {
            let day = calendar.startOfDay(for: night.date)
            if (start...end).contains(day) { byDay[day] = night.sleptMinutes }
        }
        let rebounds = byDay.compactMap { day, duration -> Int? in
            for age in 1...2 {
                guard let prior = calendar.date(byAdding: .day, value: -age, to: day),
                      let previous = byDay[prior], duration - previous >= 45
                else { return nil }
            }
            return duration
        }.sorted()

        guard byDay.count >= 14, rebounds.count >= 2 else {
            minutes = SleepMath.defaultNeedMinutes
            isFallback = true
            return
        }
        let median = (rebounds[(rebounds.count - 1) / 2] + rebounds[rebounds.count / 2]) / 2
        minutes = min(Self.maximumMinutes, max(Self.minimumMinutes, median))
        isFallback = false
    }
}
