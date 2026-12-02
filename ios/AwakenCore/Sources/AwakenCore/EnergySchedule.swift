import Foundation

public struct EnergySchedule: Codable, Equatable, Sendable {
    public struct Window: Equatable, Sendable {
        public let startMinute: Int
        public let endMinute: Int

        public var startTime: String { SleepMath.formatTime(startMinute) }
        public var endTime: String { SleepMath.formatTime(endMinute) }

        public init(startMinute: Int, endMinute: Int) {
            self.startMinute = startMinute
            self.endMinute = endMinute
        }

        fileprivate func afterWake(_ wake: Int) -> Window {
            Window(
                startMinute: SleepMath.wrapTime(wake + startMinute),
                endMinute: SleepMath.wrapTime(wake + endMinute)
            )
        }
    }

    public struct Offsets: Equatable, Sendable {
        public let grogginess = Window(startMinute: 0, endMinute: 90)
        public let morningPeak = Window(startMinute: 120, endMinute: 300)
        public let afternoonDip = Window(startMinute: 420, endMinute: 540)
        public let eveningPeak = Window(startMinute: 600, endMinute: 720)
        public let windDown: Window
        public let melatonin: Window
        public let caffeineCutoff: Int
        public let morningLight = Window(startMinute: 0, endMinute: 30)
        public let bedtime: Int

        public init(needMinutes: Int) {
            bedtime = SleepMath.dayMinutes - needMinutes
            windDown = Window(startMinute: bedtime - 90, endMinute: bedtime)
            melatonin = Window(startMinute: bedtime, endMinute: bedtime + 60)
            caffeineCutoff = bedtime - 600
        }
    }

    public let wakeMinutes: Int
    public let needMinutes: Int
    public var offsets: Offsets { Offsets(needMinutes: needMinutes) }

    public init(wakeMinutes: Int, needMinutes: Int = SleepMath.defaultNeedMinutes) {
        self.wakeMinutes = SleepMath.wrapTime(wakeMinutes)
        self.needMinutes = needMinutes
    }

    public static func typicalWakeMinutes(nights: [SleepNight], calendar: Calendar = .current) -> Int {
        let times = SleepMath.recentNights(nights).prefix(SleepMath.debtNights).map {
            SleepMath.minutesSinceMidnight($0.wakeTime, calendar: calendar)
        }
        func distance(from minute: Int) -> Int {
            times.reduce(0) { sum, other in
                let direct = abs(minute - other)
                return sum + min(direct, SleepMath.dayMinutes - direct)
            }
        }
        return times.min { distance(from: $0) < distance(from: $1) } ?? SleepMath.defaultWakeMinutes
    }

    public var grogginess: Window { offsets.grogginess.afterWake(wakeMinutes) }
    public var morningPeak: Window { offsets.morningPeak.afterWake(wakeMinutes) }
    public var afternoonDip: Window { offsets.afternoonDip.afterWake(wakeMinutes) }
    public var eveningPeak: Window { offsets.eveningPeak.afterWake(wakeMinutes) }
    public var windDown: Window { offsets.windDown.afterWake(wakeMinutes) }
    public var caffeineCutoff: Int { SleepMath.wrapTime(wakeMinutes + offsets.caffeineCutoff) }
    public var morningLight: Window { offsets.morningLight.afterWake(wakeMinutes) }
    public var melatonin: Window { offsets.melatonin.afterWake(wakeMinutes) }
    public var bedtime: Int { SleepMath.wrapTime(wakeMinutes + offsets.bedtime) }
}
