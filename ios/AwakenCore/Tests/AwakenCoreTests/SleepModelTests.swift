import AwakenCore
import Foundation
import XCTest

final class SleepModelTests: XCTestCase {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }()

    func testWeightedDebtNormalizesFourteenNightsAndValuesRecentShortfallsMore() {
        XCTAssertEqual(debt((1...14).map { night($0, 420) }), 840)
        let recent = (1...14).map { night($0, $0 == 14 ? 420 : 480) }
        let older = (1...14).map { night($0, $0 == 1 ? 420 : 480) }
        XCTAssertEqual(Double(debt(recent)) / 840, 0.15, accuracy: 0.005)
        XCTAssertLessThan(debt(older), debt(recent))
        XCTAssertEqual(debt([night(1, 120), night(15, 480)]), 0)
        let sparse = HomeMetrics(nights: [night(1, 120), night(15, 480)], naps: [date(16): 45], calendar: calendar)
        XCTAssertEqual(sparse.debtWindow, date(3)...date(16))
        XCTAssertEqual(sparse.nightsInDebtWindow, 1)
    }

    func testSurplusAndNapsReduceDebtWithoutMakingItNegative() {
        let short = night(5, 420)
        XCTAssertLessThan(debt([short, night(6, 510)]), debt([short]))
        XCTAssertEqual(debt([short, night(6, 600)]), 0)
        XCTAssertEqual(debt([short], naps: [short.date: 30]), 64)
        XCTAssertEqual(debt([short], naps: [date(6): 30]), 47)
        XCTAssertEqual(debt([short], naps: [short.date: 90]), 0)
    }

    func testCalibrationMatchesTargetAcrossSurfacesAndResetRestoresWeightedDebt() throws {
        let nights = (1...14).map { night($0, 420) }
        let calibration = SleepDebtCalibration(targetMinutes: 630, date: date(14, 12), nights: nights, calendar: calendar)
        XCTAssertEqual(calibration.computedMinutes, 840)
        XCTAssertEqual(debt(nights, calibration: calibration), 630)
        XCTAssertEqual(HomeMetrics(nights: nights, calibration: calibration, calendar: calendar).debtMinutes, 630)
        let snapshot = WidgetSnapshot(nights: nights, calibration: calibration, calendar: calendar)
        XCTAssertEqual(snapshot.debtMinutes, 630)
        XCTAssertEqual(snapshot.schedule, WidgetSnapshot(nights: nights, calendar: calendar).schedule)
        let restored = try JSONDecoder().decode(WidgetSnapshot.self, from: JSONEncoder().encode(snapshot))
        XCTAssertEqual(restored.debtCalibration, calibration)
        XCTAssertEqual(debt(nights), 840)
    }

    func testCalibrationFadesWithNewNightsAndClampsAtZero() {
        let nights = (1...14).map { night($0, 420) }
        let calibration = SleepDebtCalibration(targetMinutes: 630, date: date(14, 12), nights: nights, calendar: calendar)
        let withShort = nights + [night(15, 390)]
        let withLong = withShort + [night(16, 600)]
        XCTAssertGreaterThan(debt(withShort, calibration: calibration), 630)
        XCTAssertLessThan(debt(withLong, calibration: calibration), debt(withShort, calibration: calibration))
        XCTAssertEqual(calibration.effectiveOffset(for: withShort), -195)
        let afterFourteen = nights + (15...28).map { night($0, 480) }
        XCTAssertEqual(calibration.effectiveOffset(for: afterFourteen), 0)
        XCTAssertFalse(calibration.isActive(for: afterFourteen))
        XCTAssertEqual(debt(afterFourteen, calibration: calibration), debt(afterFourteen))
        let repaid = nights + [night(15, 960)]
        XCTAssertEqual(debt(repaid, calibration: calibration), 0)
    }

    func testCalibrationIsExactWithSparseHistoryAndDoesNotFadeForBackfillOrNaps() {
        let nights = [night(11, 420)]
        let calibration = SleepDebtCalibration(targetMinutes: 630, date: date(14, 12), nights: nights, calendar: calendar)
        XCTAssertEqual(debt(nights, calibration: calibration), 630)
        XCTAssertEqual(calibration.effectiveOffset(for: nights + [night(13, 420)]), 630 - debt(nights))
        XCTAssertEqual(debt(nights, naps: [date(11): 30], calibration: calibration), 567)
        let empty = SleepDebtCalibration(targetMinutes: 630, date: date(14), nights: [], calendar: calendar)
        XCTAssertEqual(WidgetSnapshot(nights: [], calibration: empty, calendar: calendar).debtMinutes, 630)
    }

    func testNeedEstimateUsesReboundsAndAppliesBothClamps() {
        for (short, rebound, expected) in [(405, 540, 540), (210, 270, 300), (600, 720, 690)] {
            let estimate = estimateNeed((1...14).map { night($0, $0.isMultiple(of: 4) ? rebound : short) })
            XCTAssertEqual(estimate.minutes, expected)
            XCTAssertFalse(estimate.isFallback)
        }
    }

    func testNeedFallbackForSparseOldOrNonconsecutiveReadings() {
        XCTAssertTrue(estimateNeed((1...10).map { night($0, $0.isMultiple(of: 4) ? 540 : 405) }).isFallback)
        XCTAssertTrue(estimateNeed((1...14).map { night($0, 405) }).isFallback)
        XCTAssertTrue(estimateNeed((1...14).map { night($0 * 2, $0.isMultiple(of: 4) ? 540 : 405) }).isFallback)
        let old = SleepNeedEstimate(
            nights: (1...14).map { night($0, $0.isMultiple(of: 4) ? 540 : 405) },
            endingAt: date(380), calendar: calendar
        )
        XCTAssertTrue(old.isFallback)
        XCTAssertEqual(old.minutes, 480)
    }

    func testOlderImportedNightsDoNotChangeTheNeedEstimate() {
        let recent = (370...385).map { night($0, $0.isMultiple(of: 4) ? 540 : 405) }
        let older = (1...20).map { night($0, $0.isMultiple(of: 4) ? 680 : 550) }
        let estimate = SleepNeedEstimate(nights: older + recent, endingAt: date(385), calendar: calendar)
        XCTAssertEqual(estimate.minutes, 540)
        XCTAssertFalse(estimate.isFallback)
    }

    func testTypicalWakeIgnoresLatestOutlierAndHandlesMidnight() {
        let times = [1430, 0, 10, 720]
        let nights = times.enumerated().map { night($0.offset + 1, 480, wake: $0.element) }
        XCTAssertEqual(EnergySchedule.typicalWakeMinutes(nights: nights, calendar: calendar), 10)
        XCTAssertEqual(EnergySchedule.typicalWakeMinutes(nights: [], calendar: calendar), 420)
        let snapshot = WidgetSnapshot(nights: nights, calendar: calendar)
        XCTAssertEqual(snapshot.wakeMinutes, 10)
        XCTAssertEqual(snapshot.schedule.melatonin.startTime, "16:10")
        XCTAssertEqual(snapshot.schedule.melatonin.endTime, "17:10")
    }

    private func estimateNeed(_ nights: [SleepNight]) -> SleepNeedEstimate {
        SleepNeedEstimate(nights: nights, endingAt: date(31), calendar: calendar)
    }

    private func debt(_ nights: [SleepNight], naps: [Date: Int] = [:], calibration: SleepDebtCalibration? = nil) -> Int {
        SleepMath.weightedSleepDebt(nights, naps: naps, calibration: calibration, calendar: calendar)
    }

    private func night(_ day: Int, _ minutes: Int, wake: Int = 420) -> SleepNight {
        let end = date(day).addingTimeInterval(Double(wake * 60))
        return SleepNight(date: date(day), bedtime: end.addingTimeInterval(Double(-minutes * 60)),
                          wakeTime: end, sleptMinutes: minutes)
    }

    private func date(_ day: Int, _ hour: Int = 0) -> Date {
        Date(timeIntervalSince1970: TimeInterval(day * 86_400 + hour * 3600))
    }
}
