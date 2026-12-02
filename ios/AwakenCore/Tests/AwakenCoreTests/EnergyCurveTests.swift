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
        XCTAssertEqual(curve.currentWindow(at: 23 * 60)?.id, .melatonin)
        XCTAssertEqual(curve.currentWindow(at: 0)?.id, .overnight)
        XCTAssertEqual(curve.nextWindow(after: 0).id, .grogginess)
    }

    func testReadingReportsGapsRangesAndCutoff() throws {
        let curve = EnergyCurve(schedule: schedule)
        XCTAssertNil(curve.reading(at: 8 * 60 + 59).window)
        let morning = curve.reading(at: 9 * 60)
        let window = try XCTUnwrap(morning.window)
        XCTAssertEqual(window.id, .morningPeak)
        XCTAssertEqual(curve.minute(of: window.startOffset), 9 * 60)
        XCTAssertEqual(curve.minute(of: window.endOffset), 12 * 60)
        XCTAssertEqual(morning.level, curve.energy(at: 9 * 60))
        XCTAssertFalse(curve.reading(at: 13 * 60).isPastCaffeineCutoff)
        XCTAssertTrue(curve.reading(at: 13 * 60 + 1).isPastCaffeineCutoff)
        XCTAssertEqual(curve.reading(at: 23 * 60 - 1).window?.id, .windDown)
        XCTAssertEqual(curve.reading(at: 23 * 60).window?.id, .melatonin)
        XCTAssertEqual(curve.reading(at: 24 * 60 + 20), curve.reading(at: 20))
        XCTAssertEqual(curve.reading(at: 20).window?.id, .overnight)
        XCTAssertTrue(curve.reading(at: 20).isPastCaffeineCutoff)
        XCTAssertFalse(curve.reading(at: 7 * 60).isPastCaffeineCutoff)
    }

    func testWindowThatCrossesMidnightRemainsActive() {
        let curve = EnergyCurve(schedule: EnergySchedule(wakeMinutes: 8 * 60 + 30, needMinutes: 8 * 60))
        XCTAssertEqual(curve.currentWindow(at: 23 * 60 + 55)?.id, .windDown)
        XCTAssertEqual(curve.currentWindow(at: 0)?.id, .windDown)
        XCTAssertEqual(curve.nextWindow(after: 0).id, .melatonin)
        XCTAssertEqual(curve.currentWindow(at: 30)?.id, .melatonin)
        XCTAssertEqual(curve.currentWindow(at: 90)?.id, .overnight)
    }
}
