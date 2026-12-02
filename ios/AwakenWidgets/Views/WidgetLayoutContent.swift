import AwakenCore
import Foundation

struct WidgetLayoutContent: Sendable {
    let date: Date
    let debtMinutes: Int?
    let goalMinutes: Int
    let wakeMinutes: Int?
    let elapsedMinutes: Int?
    let current: WidgetLayoutWindow?
    let next: [WidgetLayoutWindow]
    let caffeineCutoff: Date?
    let bedtime: Date?

    static func empty(at date: Date = .now) -> Self {
        Self(
            date: date, debtMinutes: nil, goalMinutes: SleepMath.defaultNeedMinutes,
            wakeMinutes: nil, elapsedMinutes: nil, current: nil, next: [],
            caffeineCutoff: nil, bedtime: nil
        )
    }
}

struct WidgetLayoutWindow: Sendable {
    enum Kind: Sendable {
        case grogginess, morningLight, morningPeak, afternoonDip, eveningPeak, windDown
    }

    let kind: Kind
    let start: Date
    let end: Date

    var range: String { "\(Self.clock(start)) – \(Self.clock(end))" }

    static func clock(_ date: Date) -> String {
        SleepMath.formatTime(SleepMath.minutesSinceMidnight(date))
    }
}
