import AwakenCore
import Foundation

extension WidgetLayoutContent {
    init(snapshot: WidgetSnapshot, date: Date, calendar: Calendar = .current) {
        guard snapshot.nightCount > 0 else {
            self = .empty(at: date)
            return
        }
        let rhythm = snapshot.rhythm(at: date, calendar: calendar)

        func layout(_ window: WidgetEnergyWindow) -> WidgetLayoutWindow {
            let kind: WidgetLayoutWindow.Kind
            switch window.kind {
            case .grogginess: kind = .grogginess
            case .morningPeak: kind = .morningPeak
            case .afternoonDip: kind = .afternoonDip
            case .eveningPeak: kind = .eveningPeak
            case .windDown: kind = .windDown
            }
            return WidgetLayoutWindow(kind: kind, start: window.start, end: window.end)
        }

        self.init(
            date: date, debtMinutes: snapshot.debtMinutes, goalMinutes: snapshot.needMinutes,
            wakeMinutes: snapshot.wakeMinutes,
            elapsedMinutes: SleepMath.wrapTime(
                SleepMath.minutesSinceMidnight(date, calendar: calendar) - snapshot.wakeMinutes
            ),
            current: rhythm.current.map(layout), next: rhythm.upcoming.map(layout),
            caffeineCutoff: rhythm.caffeineCutoff, bedtime: rhythm.bedtime
        )
    }
}
