import AwakenCore
import XCTest

final class EnergyCurveTests: XCTestCase {
    private let schedule = EnergySchedule(wakeMinutes: 7 * 60, needMinutes: 8 * 60)

    func testExtremaAreInsideTheirScheduledWindows() throws {
        let curve = EnergyCurve(schedule: schedule)
        for (kind, window, isPeak) in [
            (EnergyCurve.Kind.morningPeak, schedule.morningPeak, true),
            (.afternoonDip, schedule.afternoonDip, false),
            (.eveningPeak, schedule.eveningPeak, true)
        ] {
            let annotation = try XCTUnwrap(curve.annotations.first { $0.id == kind })
            let minute = curve.minute(of: annotation.anchorOffset)
            XCTAssertGreaterThan(minute, window.startMinute)
            XCTAssertLessThan(minute, window.endMinute)
            let comparisons = (window.startMinute..<window.endMinute).filter { $0 != minute }
            for neighbor in comparisons {
                if isPeak {
                    XCTAssertGreaterThan(curve.energy(at: minute), curve.energy(at: neighbor))
                } else {
                    XCTAssertLessThan(curve.energy(at: minute), curve.energy(at: neighbor))
                }
            }
            XCTAssertTrue(curve.samples(every: 7).contains { $0.minute == minute })
        }
    }

    func testEnergyIsBoundedAndRepeatsAtMidnight() {
        let curve = EnergyCurve(schedule: schedule)
        let samples = curve.samples(every: 1)
        XCTAssertEqual(samples.map(\.minute), Array(0...SleepMath.dayMinutes))
        XCTAssertTrue(samples.allSatisfy { (0...1).contains($0.level) })
        XCTAssertEqual(samples.first?.level, samples.last?.level)
        XCTAssertEqual(curve.energy(at: -1), curve.energy(at: 1439))
        XCTAssertGreaterThan(curve.energy(at: 8 * 60), curve.energy(at: 7 * 60))
        XCTAssertLessThan(curve.energy(at: 23 * 60), curve.energy(at: 22 * 60))
    }

    func testCurrentAndNextWindowsUseHalfOpenRanges() {
        let curve = EnergyCurve(schedule: schedule)
        XCTAssertEqual(curve.currentWindow(at: 7 * 60)?.id, .grogginess)
        XCTAssertNil(curve.currentWindow(at: 8 * 60 + 30))
        XCTAssertEqual(curve.currentWindow(at: 9 * 60)?.id, .morningPeak)
        XCTAssertNil(curve.currentWindow(at: 12 * 60))
        XCTAssertEqual(curve.currentWindow(at: 15 * 60)?.id, .afternoonDip)
        XCTAssertEqual(curve.nextWindow(after: 15 * 60).id, .eveningPeak)
        XCTAssertEqual(curve.currentWindow(at: 23 * 60)?.id, .overnight)
        XCTAssertEqual(curve.currentWindow(at: 0)?.id, .overnight)
        XCTAssertEqual(curve.nextWindow(after: 0).id, .grogginess)
    }

    func testWindowThatCrossesMidnightRemainsActive() {
        let curve = EnergyCurve(schedule: EnergySchedule(wakeMinutes: 8 * 60 + 30, needMinutes: 8 * 60))
        XCTAssertEqual(curve.currentWindow(at: 23 * 60 + 55)?.id, .windDown)
        XCTAssertEqual(curve.currentWindow(at: 0)?.id, .windDown)
        XCTAssertEqual(curve.nextWindow(after: 0).id, .overnight)
        XCTAssertEqual(curve.currentWindow(at: 30)?.id, .overnight)
    }
}
