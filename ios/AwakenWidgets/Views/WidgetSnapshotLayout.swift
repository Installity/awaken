import AwakenCore
import Foundation

extension WidgetLayoutContent {
    init(snapshot: WidgetSnapshot, date: Date, calendar: Calendar = .current) {
        guard snapshot.nightCount > 0 || snapshot.debtCalibration != nil else {
            self = .empty(at: date)
            return
        }
        let rhythm = snapshot.rhythm(at: date, calendar: calendar)

        func layout(_ window: WidgetEnergyWindow) -> WidgetLayoutWindow {
            WidgetLayoutWindow(kind: .init(window.kind), start: window.start, end: window.end)
        }

        self.init(
            date: date, debtMinutes: snapshot.debtMinutes, goalMinutes: snapshot.needMinutes,
            wakeMinutes: snapshot.wakeMinutes,
            elapsedMinutes: SleepMath.wrapTime(
                SleepMath.minutesSinceMidnight(date, calendar: calendar) - snapshot.wakeMinutes
            ),
            current: rhythm.current.map(layout), next: rhythm.upcoming.map(layout),
            nextWake: rhythm.nextWake, caffeineCutoff: rhythm.caffeineCutoff, bedtime: rhythm.bedtime
        )
    }
}

extension WidgetLayoutWindow.Kind {
    init(_ kind: WidgetEnergyWindow.Kind) {
        switch kind {
        case .grogginess: self = .grogginess
        case .morningPeak: self = .morningPeak
        case .afternoonDip: self = .afternoonDip
        case .eveningPeak: self = .eveningPeak
        case .windDown: self = .windDown
        case .melatonin: self = .melatonin
        }
    }
}
