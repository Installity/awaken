import Foundation

public struct HomeMetrics: Equatable, Sendable {
    public static let debtGaugeCapMinutes = 20 * 60

    public let debtMinutes: Int
    public let debtDeltaMinutes: Int
    public let energyPotential: Int
    public let isDebtCalibrated: Bool

    public init(
        nights: [SleepNight], needMinutes: Int = SleepMath.defaultNeedMinutes, naps: [Date: Int] = [:],
        calibration: SleepDebtCalibration? = nil, calendar: Calendar = .current
    ) {
        let sorted = SleepMath.recentNights(nights)
        let debt = SleepMath.weightedSleepDebt(
            sorted, needMinutes: needMinutes, naps: naps, calibration: calibration, calendar: calendar
        )
        let previousNaps = sorted.first.map { latest in naps.filter { $0.key < latest.date } } ?? [:]
        let previousDebt = SleepMath.weightedSleepDebt(
            Array(sorted.dropFirst()), needMinutes: needMinutes, naps: previousNaps,
            calibration: calibration, calendar: calendar
        )
        debtMinutes = debt
        debtDeltaMinutes = debt - previousDebt
        isDebtCalibrated = calibration?.isActive(for: nights) ?? false
        let potential = 100 - Double(debt) / 60 * 5
        energyPotential = max(0, min(100, Int(potential.rounded())))
    }

    public static func dateRange(endingAt date: Date, calendar: Calendar = .current) -> ClosedRange<Date> {
        let end = calendar.startOfDay(for: date)
        let start = calendar.date(byAdding: .day, value: 1 - SleepMath.debtNights, to: end) ?? end
        return start...end
    }

    public struct ScheduleItem: Identifiable, Equatable, Sendable {
        public enum Kind: String, Sendable {
            case morningLight, grogginess, morningPeak, afternoonDip, eveningPeak, caffeineCutoff, windDown, melatonin
        }

        public let id: Kind
        public let startMinute: Int
        public let endMinute: Int?
    }

    public static func nextUp(in schedule: EnergySchedule, at minute: Int) -> [ScheduleItem] {
        func window(_ kind: ScheduleItem.Kind, _ window: EnergySchedule.Window) -> ScheduleItem {
            ScheduleItem(id: kind, startMinute: window.startMinute, endMinute: window.endMinute)
        }

        let items = [
            window(.morningLight, schedule.morningLight),
            window(.grogginess, schedule.grogginess),
            window(.morningPeak, schedule.morningPeak),
            window(.afternoonDip, schedule.afternoonDip),
            window(.eveningPeak, schedule.eveningPeak),
            ScheduleItem(id: .caffeineCutoff, startMinute: schedule.caffeineCutoff, endMinute: nil),
            window(.windDown, schedule.windDown),
            window(.melatonin, schedule.melatonin)
        ]
        let now = SleepMath.wrapTime(minute)
        return Array(items.sorted {
            SleepMath.wrapTime($0.startMinute - now) < SleepMath.wrapTime($1.startMinute - now)
        }.prefix(3))
    }
}
