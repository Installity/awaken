import Foundation
import XCTest
import AwakenCore

final class WidgetSnapshotTests: XCTestCase {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Los_Angeles")!
        return calendar
    }()

    func testSnapshotSummarizesNightsAndRoundTripsWithoutRawRecords() throws {
        let nights = [
            SleepNight(date: date(1), bedtime: date(1, 1), wakeTime: date(1, 7), sleptMinutes: 360),
            SleepNight(date: date(2), bedtime: date(1, 22), wakeTime: date(2, 6, 15), sleptMinutes: 495),
        ]
        let snapshot = WidgetSnapshot(nights: nights, needMinutes: 450, calendar: calendar)
        XCTAssertEqual(snapshot.nightCount, 2)
        XCTAssertEqual(snapshot.debtMinutes, 71)
        XCTAssertEqual(snapshot.needMinutes, 450)
        XCTAssertEqual(snapshot.wakeMinutes, 375)
        XCTAssertEqual(snapshot.schedule.bedtime, 22 * 60 + 45)
        let data = try JSONEncoder().encode(snapshot)
        XCTAssertEqual(try JSONDecoder().decode(WidgetSnapshot.self, from: data), snapshot)
        let fields = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(Set(fields.keys), ["nightCount", "debtMinutes", "schedule"])
    }

    func testSnapshotReadsBeforeAndAfterCalibrationFieldWasAdded() throws {
        struct PreviousSnapshot: Decodable {
            let nightCount: Int
            let debtMinutes: Int
            let schedule: EnergySchedule
        }

        let previous = Data(#"{"nightCount":14,"debtMinutes":750,"schedule":{"wakeMinutes":420,"needMinutes":480}}"#.utf8)
        let upgraded = try JSONDecoder().decode(WidgetSnapshot.self, from: previous)
        XCTAssertEqual(upgraded.debtMinutes, 750)
        XCTAssertNil(upgraded.debtCalibration)

        let calibration = SleepDebtCalibration(targetMinutes: 630, date: date(2), nights: [], calendar: calendar)
        let current = WidgetSnapshot(nights: [], calibration: calibration, calendar: calendar)
        let rolledBack = try JSONDecoder().decode(PreviousSnapshot.self, from: JSONEncoder().encode(current))
        XCTAssertEqual(rolledBack.nightCount, current.nightCount)
        XCTAssertEqual(rolledBack.debtMinutes, current.debtMinutes)
        XCTAssertEqual(rolledBack.schedule, current.schedule)
    }

    func testWindowBoundariesAndGapChooseCurrentAndUpcoming() {
        let snapshot = WidgetSnapshot.sample
        let active = snapshot.rhythm(at: date(2, 9), calendar: calendar)
        XCTAssertEqual(active.current?.name, "Morning peak")
        XCTAssertEqual(active.current?.start, date(2, 9))
        XCTAssertEqual(active.current?.end, date(2, 12))
        XCTAssertEqual(active.upcoming.map(\.kind), [.afternoonDip, .eveningPeak])
        XCTAssertEqual(active.upcoming.map(\.start), [date(2, 14), date(2, 17)])
        XCTAssertEqual(active.caffeineCutoff, date(2, 13))
        XCTAssertEqual(active.bedtime, date(2, 23))
        XCTAssertEqual(active.nextWake, date(3, 7))

        let gap = snapshot.rhythm(at: date(2, 12), calendar: calendar)
        XCTAssertNil(gap.current)
        XCTAssertEqual(gap.upcoming.first?.start, date(2, 14))
        XCTAssertEqual(snapshot.rhythm(at: date(2, 6), calendar: calendar).nextWake, date(2, 7))

        let afterBedtime = snapshot.rhythm(at: date(2, 23, 30), calendar: calendar)
        XCTAssertEqual(afterBedtime.upcoming.map(\.start), [date(3, 7), date(3, 9)])
        XCTAssertEqual(afterBedtime.bedtime, date(3, 23))
    }

    func testWindowCrossingMidnightKeepsItsOriginalStartAndTomorrowCountdown() {
        let snapshot = makeSnapshot(wakeMinutes: 22 * 60 + 45)
        let before = snapshot.rhythm(at: date(2, 23, 45), calendar: calendar)
        let after = snapshot.rhythm(at: date(3, 0, 5), calendar: calendar)
        XCTAssertEqual(before.current, after.current)
        XCTAssertEqual(after.current?.kind, .grogginess)
        XCTAssertEqual(after.current?.start, date(2, 22, 45))
        XCTAssertEqual(after.current?.end, date(3, 0, 15))
        XCTAssertEqual(before.upcoming.map(\.start), [date(3, 0, 45), date(3, 5, 45)])
        XCTAssertEqual(after.upcoming, before.upcoming)
        XCTAssertNil(snapshot.rhythm(at: date(3, 0, 15), calendar: calendar).current)
        XCTAssertTrue(WidgetTimeline(snapshot: snapshot, now: date(3), calendar: calendar).dates.contains(date(3, 0, 15)))
    }

    func testTimelineContainsAllBoundariesAndRefreshesAtWakeOrMidnight() {
        let snapshot = makeSnapshot(wakeMinutes: 7 * 60 + 13)
        let now = date(2, 6, 45)
        let timeline = WidgetTimeline(snapshot: snapshot, now: now, calendar: calendar)
        XCTAssertEqual(timeline.refreshDate, date(2, 7, 13))
        XCTAssertEqual(timeline.dates, Array(Set(timeline.dates)).sorted())
        XCTAssertEqual(timeline.dates.first, now)
        XCTAssertTrue(timeline.dates.allSatisfy { $0 < date(3) })
        for boundary in [
            date(2, 7, 13), date(2, 7, 43), date(2, 8, 43), date(2, 9, 13), date(2, 12, 13),
            date(2, 14, 13), date(2, 13, 13), date(2, 16, 13), date(2, 17, 13), date(2, 19, 13),
            date(2, 21, 43), date(2, 23, 13),
        ] {
            XCTAssertTrue(timeline.dates.contains(boundary), "Missing boundary \(boundary)")
        }
        let afterWake = WidgetTimeline(snapshot: snapshot, now: date(2, 7, 13), calendar: calendar)
        XCTAssertEqual(afterWake.refreshDate, date(3))
        XCTAssertTrue(afterWake.dates.contains(date(2, 8)))
    }

    func testEmptyTimelineAndDefaultWake() {
        let snapshot = WidgetSnapshot(nights: [], calendar: calendar)
        XCTAssertEqual(snapshot.nightCount, 0)
        XCTAssertEqual(snapshot.debtMinutes, 0)
        XCTAssertEqual(snapshot.wakeMinutes, SleepMath.defaultWakeMinutes)
        let now = date(2, 10)
        XCTAssertEqual(WidgetTimeline(snapshot: snapshot, now: now, calendar: calendar).dates, [now])
    }

    func testSpringForwardUsesLocalClockAndNextMidnight() {
        let snapshot = makeSnapshot(wakeMinutes: 2 * 60 + 15)
        let now = date(8, 1, 59, month: 3)
        let wake = date(8, 3, month: 3)
        let timeline = WidgetTimeline(snapshot: snapshot, now: now, calendar: calendar)
        XCTAssertEqual(timeline.refreshDate, wake)
        XCTAssertEqual(timeline.dates.filter { $0 == wake }.count, 1)
        let atWake = snapshot.rhythm(at: wake, calendar: calendar)
        XCTAssertEqual(atWake.current?.end, date(8, 3, 45, month: 3))
        XCTAssertEqual(atWake.upcoming.first?.start, date(8, 4, 15, month: 3))
        let afterWake = WidgetTimeline(snapshot: snapshot, now: wake, calendar: calendar)
        XCTAssertEqual(afterWake.refreshDate, date(9, month: 3))
        XCTAssertEqual(afterWake.refreshDate.timeIntervalSince(date(8, month: 3)), 23 * 3600)
    }

    func testFallBackUsesFirstWakeAndDoesNotRestartAtRepeatedClockTime() {
        let snapshot = makeSnapshot(wakeMinutes: 90)
        let firstWake = date(1, 1, 30, month: 11)
        let secondWake = firstWake.addingTimeInterval(3600)
        XCTAssertEqual(SleepMath.minutesSinceMidnight(secondWake, calendar: calendar), 90)
        let before = WidgetTimeline(snapshot: snapshot, now: date(1, month: 11), calendar: calendar)
        XCTAssertEqual(before.refreshDate, firstWake)
        let repeated = snapshot.rhythm(at: secondWake, calendar: calendar)
        XCTAssertEqual(repeated.current?.start, firstWake)
        XCTAssertEqual(repeated.current?.end, date(1, 3, month: 11))
        let after = WidgetTimeline(snapshot: snapshot, now: secondWake, calendar: calendar)
        XCTAssertEqual(after.refreshDate, date(2, month: 11))
        XCTAssertEqual(after.refreshDate.timeIntervalSince(date(1, month: 11)), 25 * 3600)
    }

    func testEnergyAxisAlignsPhaseLabelsWithTheirScheduleMidpoints() {
        let snapshot = WidgetSnapshot.sample
        let axis = WidgetEnergyAxis(wakeMinutes: snapshot.wakeMinutes)
        XCTAssertEqual(axis.labelPositions(minimumGap: 0), [450, 720, 900])
        let windows = [snapshot.schedule.morningPeak, snapshot.schedule.afternoonDip, snapshot.schedule.eveningPeak]
        XCTAssertEqual(WidgetEnergyAxis.bands.map(\.kind), [.morningPeak, .afternoonDip, .eveningPeak])
        for (band, window) in zip(WidgetEnergyAxis.bands, windows) {
            XCTAssertEqual(axis.position(afterWake: band.offsets.startMinute), axis.position(clockMinute: window.startMinute))
            XCTAssertEqual(axis.position(afterWake: band.offsets.endMinute), axis.position(clockMinute: window.endMinute))
            let position = axis.position(afterWake: band.midpoint)
            XCTAssertEqual(position, axis.position(clockMinute: (window.startMinute + window.endMinute) / 2))
            XCTAssertEqual(axis.wakeOffset(at: position), band.midpoint)
        }
    }

    func testEnergyAxisWrapsPhasesAcrossTheDisplayBoundary() {
        let axis = WidgetEnergyAxis(wakeMinutes: 23 * 60)
        let morning = WidgetEnergyAxis.bands[0]
        XCTAssertEqual(axis.position(afterWake: morning.offsets.startMinute), 22 * 60)
        XCTAssertEqual(axis.position(afterWake: morning.offsets.endMinute), 60)
        XCTAssertEqual(axis.position(afterWake: morning.midpoint), 23 * 60 + 30)
        XCTAssertEqual(axis.position(clockMinute: 3 * 60), 0)
        XCTAssertEqual(axis.wakeOffset(at: 0), axis.wakeOffset(at: SleepMath.dayMinutes))
    }

    func testEnergyAxisKeepsLabelsApartNearBothEnds() {
        for wake in [395, 705, 765, 900, 1080, 1380] {
            let positions = WidgetEnergyAxis(wakeMinutes: wake).labelPositions(minimumGap: 250)
            XCTAssertEqual(positions.count, 3)
            let sorted = positions.sorted()
            XCTAssertTrue(sorted.allSatisfy { (0...SleepMath.dayMinutes).contains($0) })
            XCTAssertGreaterThanOrEqual(sorted[1] - sorted[0], 250)
            XCTAssertGreaterThanOrEqual(sorted[2] - sorted[1], 250)
        }
    }

    private func makeSnapshot(wakeMinutes: Int) -> WidgetSnapshot {
        let night = SleepNight(date: date(2), bedtime: date(1, 23), wakeTime: date(2, 7), sleptMinutes: 480)
        return WidgetSnapshot(nights: [night], wakeMinutes: wakeMinutes, calendar: calendar)
    }

    private func date(_ day: Int, _ hour: Int = 0, _ minute: Int = 0, month: Int = 1) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute))!
    }
}
