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

        var title: LocalizedStringResource {
            switch self {
            case .grogginess: "Grogginess"
            case .morningLight: "Morning light"
            case .morningPeak: "Morning peak"
            case .afternoonDip: "Afternoon dip"
            case .eveningPeak: "Evening peak"
            case .windDown: "Wind-down"
            }
        }

        var icon: String {
            switch self {
            case .grogginess: "sun.horizon"
            case .morningLight: "sun.max"
            case .morningPeak: "sparkles"
            case .afternoonDip: "waveform.path"
            case .eveningPeak: "bolt"
            case .windDown: "moon"
            }
        }
    }

    let kind: Kind
    let start: Date
    let end: Date

    var range: String { "\(Self.clock(start)) – \(Self.clock(end))" }

    static func clock(_ date: Date) -> String {
        SleepMath.formatTime(SleepMath.minutesSinceMidnight(date))
    }
}
