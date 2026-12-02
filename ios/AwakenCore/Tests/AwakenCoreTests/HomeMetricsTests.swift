import AwakenCore
import Foundation
import XCTest

final class HomeMetricsTests: XCTestCase {
    func testFourteenCalendarDaysAcrossDaylightSaving() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        let now = calendar.date(from: DateComponents(year: 2026, month: 3, day: 14, hour: 19))!
        let range = HomeMetrics.dateRange(endingAt: now, calendar: calendar)
        XCTAssertEqual(range.lowerBound, calendar.date(from: DateComponents(year: 2026, month: 3, day: 1)))
        XCTAssertEqual(range.upperBound, calendar.startOfDay(for: now))
    }

    func testDebtDeltaRecomputesThePreviousFourteenLoggedNights() {
        let previous = [night(1, 360)] + (2...14).map { night($0, 480) }
        let metrics = HomeMetrics(nights: previous + [night(15, 435)])
        XCTAssertEqual(metrics.debtMinutes, 95)
        XCTAssertEqual(metrics.debtDeltaMinutes, 53)

        let withShortNight = HomeMetrics(nights: [night(2, 435), night(1, 480)])
        XCTAssertEqual(withShortNight.debtDeltaMinutes, 95)

        let repaid = HomeMetrics(nights: [night(1, 450), night(2, 540)])
        XCTAssertEqual(repaid.debtDeltaMinutes, -64)
    }

    func testEnergyPotentialRoundsAndClamps() {
        let empty = HomeMetrics(nights: [])
        XCTAssertEqual(empty.debtDeltaMinutes, 0)
        XCTAssertEqual(empty.energyPotential, 100)

        let sample = HomeMetrics(nights: (1...10).map { night($0, 405) })
        XCTAssertEqual(sample.debtMinutes, 920)
        XCTAssertEqual(sample.energyPotential, 23)
        XCTAssertEqual(HomeMetrics(nights: (1...14).map { night($0, 360) }).energyPotential, 0)
    }

    func testNextUpOrdersEventsAndWindowsAcrossMidnight() {
        let schedule = EnergySchedule(wakeMinutes: 9 * 60, needMinutes: 450)
        let upcoming = HomeMetrics.nextUp(in: schedule, at: 23 * 60)
        XCTAssertEqual(upcoming.map(\.id), [.windDown, .melatonin, .morningLight])
        XCTAssertEqual(upcoming.map(\.startMinute), [0, 90, 540])
        XCTAssertEqual(upcoming.map(\.endMinute), [90, 150, 570])
    }

    func testNextUpKeepsMidnightSpanningRangesAndTiedStarts() {
        let schedule = EnergySchedule(wakeMinutes: 22 * 60 + 45, needMinutes: 450)
        let upcoming = HomeMetrics.nextUp(in: schedule, at: schedule.wakeMinutes)
        XCTAssertEqual(upcoming.map(\.id), [.morningLight, .grogginess, .morningPeak])
        XCTAssertEqual(upcoming[1].startMinute, 22 * 60 + 45)
        XCTAssertEqual(upcoming[1].endMinute, 15)
        XCTAssertEqual(HomeMetrics.nextUp(in: schedule, at: schedule.wakeMinutes + 1).first?.id, .morningPeak)
    }

    private func night(_ day: Int, _ minutes: Int) -> SleepNight {
        let date = Date(timeIntervalSince1970: TimeInterval(day * 86_400))
        return SleepNight(date: date, bedtime: date, wakeTime: date, sleptMinutes: minutes)
    }
}
