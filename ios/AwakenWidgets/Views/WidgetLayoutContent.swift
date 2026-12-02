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

    init(
        date: Date, debtMinutes: Int?, goalMinutes: Int, wakeMinutes: Int?, elapsedMinutes: Int?,
        current: WidgetLayoutWindow?, next: [WidgetLayoutWindow], caffeineCutoff: Date?, bedtime: Date?
    ) {
        self.date = date
        self.debtMinutes = debtMinutes
        self.goalMinutes = goalMinutes
        self.wakeMinutes = wakeMinutes
        self.elapsedMinutes = elapsedMinutes
        self.current = current
        self.next = next
        self.caffeineCutoff = caffeineCutoff
        self.bedtime = bedtime
    }

    init(snapshot: WidgetSnapshot, date: Date) {
        guard snapshot.nightCount > 0 else {
            self = .empty(at: date)
            return
        }

        let rhythm = snapshot.rhythm(at: date)
        self.init(
            date: date, debtMinutes: snapshot.debtMinutes, goalMinutes: snapshot.needMinutes,
            wakeMinutes: snapshot.wakeMinutes,
            elapsedMinutes: SleepMath.wrapTime(SleepMath.minutesSinceMidnight(date) - snapshot.wakeMinutes),
            current: rhythm.current.map(WidgetLayoutWindow.init),
            next: rhythm.upcoming.map(WidgetLayoutWindow.init),
            caffeineCutoff: rhythm.caffeineCutoff, bedtime: rhythm.bedtime
        )
    }

    static func empty(at date: Date = .now) -> Self {
        Self(
            date: date, debtMinutes: nil, goalMinutes: SleepMath.defaultNeedMinutes,
            wakeMinutes: nil, elapsedMinutes: nil, current: nil, next: [],
            caffeineCutoff: nil, bedtime: nil
        )
    }

    static func sample(at date: Date = .now) -> Self {
        let elapsed = 245
        let wake = SleepMath.wrapTime(SleepMath.minutesSinceMidnight(date) - elapsed)
        let schedule = EnergySchedule(wakeMinutes: wake)
        let offsets = schedule.offsets

        func at(_ minute: Int) -> Date { date.addingTimeInterval(Double(minute - elapsed) * 60) }

        func window(_ kind: WidgetLayoutWindow.Kind, _ range: EnergySchedule.Window) -> WidgetLayoutWindow {
            WidgetLayoutWindow(kind: kind, start: at(range.startMinute), end: at(range.endMinute))
        }

        return Self(
            date: date, debtMinutes: 155, goalMinutes: SleepMath.defaultNeedMinutes,
            wakeMinutes: wake, elapsedMinutes: elapsed,
            current: window(.morningPeak, offsets.morningPeak),
            next: [window(.afternoonDip, offsets.afternoonDip), window(.eveningPeak, offsets.eveningPeak)],
            caffeineCutoff: at(offsets.caffeineCutoff), bedtime: at(offsets.bedtime)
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

    init(kind: Kind, start: Date, end: Date) {
        self.kind = kind
        self.start = start
        self.end = end
    }

    fileprivate init(_ window: WidgetEnergyWindow) {
        let kind: Kind = switch window.kind {
        case .grogginess: .grogginess
        case .morningPeak: .morningPeak
        case .afternoonDip: .afternoonDip
        case .eveningPeak: .eveningPeak
        case .windDown: .windDown
        }
        self.init(kind: kind, start: window.start, end: window.end)
    }

    var range: String { "\(Self.clock(start)) – \(Self.clock(end))" }

    static func clock(_ date: Date) -> String {
        SleepMath.formatTime(SleepMath.minutesSinceMidnight(date))
    }
}
