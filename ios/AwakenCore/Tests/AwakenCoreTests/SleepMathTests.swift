import Foundation
import XCTest
import AwakenCore

final class SleepMathTests: XCTestCase {
    private let calendar = Calendar(identifier: .gregorian)

    func testWebDebtFixture() {
        let durations = [420, 420, 360, 480, 540, 330, 450, 480, 360, 420, 480, 390, 420, 420]
        let nights = durations.enumerated().map { night($0 + 1, $1) }
        let debt = SleepMath.sleepDebt(nights, needMinutes: 480)
        XCTAssertEqual(debt, 750)
        XCTAssertEqual(SleepMath.formatDuration(debt), "12h 30m")
    }

    func testSurplusOffsetsDeficitsAndBalanceCannotBeNegative() {
        XCTAssertEqual(SleepMath.sleepDebt([night(1, 360), night(2, 510)]), 90)
        XCTAssertEqual(SleepMath.sleepDebt([night(1, 540), night(2, 480)]), 0)
        XCTAssertEqual(SleepMath.sleepDebt([]), 0)
        XCTAssertEqual(SleepMath.formatDuration(0), "0h 0m")
    }

    func testDebtCountsFourteenNewestLoggedDates() {
        let oldest = night(1, 180)
        let newest = night(31, 420)
        let nights = [newest, oldest] + (4...16).map { night($0, 420) }
        XCTAssertEqual(SleepMath.sleepDebt(nights), 14 * 60)
        XCTAssertEqual(nights.first, newest)
    }

    func testCircadianRemindersFollowSleepOpportunity() {
        let schedule = EnergySchedule(wakeMinutes: 420, needMinutes: 480)
        XCTAssertEqual(times(schedule.grogginess), ["07:00", "08:30"])
        XCTAssertEqual(times(schedule.morningPeak), ["09:00", "12:00"])
        XCTAssertEqual(times(schedule.afternoonDip), ["14:00", "16:00"])
        XCTAssertEqual(times(schedule.eveningPeak), ["17:00", "19:00"])
        XCTAssertEqual(times(schedule.windDown), ["21:30", "23:00"])
        XCTAssertEqual(SleepMath.formatTime(schedule.caffeineCutoff), "13:00")
        XCTAssertEqual(times(schedule.morningLight), ["07:00", "07:30"])
        XCTAssertEqual(SleepMath.formatTime(schedule.bedtime), "23:00")
        XCTAssertEqual(times(schedule.melatonin), ["23:00", "00:00"])
    }

    func testWindowsAndClockFormattingWrapMidnight() {
        let schedule = EnergySchedule(wakeMinutes: 22 * 60 + 45, needMinutes: 450)
        XCTAssertEqual(times(schedule.grogginess), ["22:45", "00:15"])
        XCTAssertEqual(times(schedule.morningPeak), ["00:45", "03:45"])
        XCTAssertEqual(times(schedule.windDown), ["13:45", "15:15"])
        XCTAssertEqual(schedule.offsets.grogginess.startMinute, 0)
        XCTAssertEqual(schedule.offsets.grogginess.endMinute, 90)
        XCTAssertEqual(SleepMath.formatTime(EnergySchedule(wakeMinutes: 540, needMinutes: 450).bedtime), "01:30")
        XCTAssertEqual(SleepMath.formatTime(-15), "23:45")
        XCTAssertEqual(SleepMath.formatTime(24 * 60), "00:00")
    }

    func testManualLogUsesSelectedWakeDateAndWebWallClockDuration() {
        let overnight = SleepNight.manual(
            date: date(2, 12), bedtime: date(8, 23, 30), wakeTime: date(9, 7), calendar: calendar
        )
        XCTAssertEqual(overnight.date, date(2))
        XCTAssertEqual(overnight.bedtime, date(1, 23, 30))
        XCTAssertEqual(overnight.wakeTime, date(2, 7))
        XCTAssertEqual(overnight.sleptMinutes, 450)

        let sameDay = SleepNight.manual(
            date: date(3), bedtime: date(8, 2, 15), wakeTime: date(9, 9), calendar: calendar
        )
        XCTAssertEqual(sameDay.bedtime, date(3, 2, 15))
        XCTAssertEqual(sameDay.sleptMinutes, 405)
        XCTAssertEqual(SleepMath.sleepDuration(bedtimeMinutes: 480, wakeMinutes: 480), 0)
    }

    func testManualNightOverridesImportedNightForTheDay() {
        let overwrites = SleepNight(date: date(2, 12), bedtime: date(1, 23), wakeTime: date(2, 7), sleptMinutes: 480)
        let imported = [night(1, 360), night(2, 420), night(3, 450)]
        let merged = SleepNight.merged(imported: imported, manual: [overwrites], calendar: calendar)

        XCTAssertEqual(merged.map(\.date), [date(3), date(2), date(1)])
        XCTAssertEqual(merged.map(\.sleptMinutes), [450, 480, 360])
        XCTAssertEqual(merged[1].bedtime, overwrites.bedtime)
    }

    private func night(_ day: Int, _ minutes: Int) -> SleepNight {
        let wake = date(day, 7)
        return SleepNight(date: date(day), bedtime: wake.addingTimeInterval(Double(-minutes * 60)), wakeTime: wake, sleptMinutes: minutes)
    }

    private func date(_ day: Int, _ hour: Int = 0, _ minute: Int = 0) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 1, day: day, hour: hour, minute: minute))!
    }

    private func times(_ window: EnergySchedule.Window) -> [String] {
        [window.startTime, window.endTime]
    }
}
