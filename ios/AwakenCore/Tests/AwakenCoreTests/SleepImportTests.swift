import Foundation
import XCTest
import AwakenCore

final class SleepImportTests: XCTestCase {
    private var calendar: Calendar {
        var value = Calendar(identifier: .gregorian)
        value.timeZone = TimeZone(identifier: "America/New_York")!
        return value
    }

    func testOverlappingSourcesMergeAndAsleepTakesPrecedenceOverInBed() {
        let samples = [
            watch(date(1, 22), date(2, 8), .inBed),
            watch(date(1, 23), date(2, 2), .asleepCore),
            watch(date(2, 2), date(2, 4), .asleepDeep),
            watch(date(2, 4, 30), date(2, 7), .asleepREM),
            watch(date(2, 7), date(2, 8), .awake),
            cycle(date(2, 0, 30), date(2, 5), .asleepUnspecified),
        ]

        let all = SleepImport.nights(from: samples, calendar: calendar)
        XCTAssertEqual(all, [
            SleepNight(date: date(2), bedtime: date(1, 23), wakeTime: date(2, 7), sleptMinutes: 480),
        ])
        let watchOnly = SleepImport.nights(from: samples, filter: .appleWatch, calendar: calendar)
        XCTAssertEqual(watchOnly, [
            SleepNight(date: date(2), bedtime: date(1, 23), wakeTime: date(2, 7), sleptMinutes: 450),
        ])
        let cycleOnly = SleepImport.nights(from: samples, filter: .sleepCycle, calendar: calendar)
        XCTAssertEqual(cycleOnly, [
            SleepNight(date: date(2), bedtime: date(2, 0, 30), wakeTime: date(2, 5), sleptMinutes: 270),
        ])
    }

    func testOverlappingAwakeIntervalsAreSubtractedFromBothSourceTypes() {
        let samples = [
            watch(date(1, 22), date(2, 8), .inBed),
            watch(date(1, 23), date(2, 7), .asleepCore),
            watch(date(2, 3), date(2, 4), .awake),
            cycle(date(1, 22), date(2, 8), .inBed),
            cycle(date(1, 23, 30), date(2, 6, 30), .asleepUnspecified),
            cycle(date(2, 3, 30), date(2, 4, 30), .awake),
        ]
        XCTAssertEqual(SleepImport.nights(from: samples, filter: .appleWatch, calendar: calendar).first?.sleptMinutes, 420)
        XCTAssertEqual(SleepImport.nights(from: samples, filter: .sleepCycle, calendar: calendar).first?.sleptMinutes, 360)
        XCTAssertEqual(SleepImport.nights(from: samples, calendar: calendar).first?.sleptMinutes, 450)
    }

    func testSourcesCreditOnlySamplesUsedByEachNight() {
        let samples = [
            watch(date(1, 23), date(2, 7), .asleepCore),
            cycle(date(1, 22), date(2, 8), .inBed),
            cycle(date(2, 23), date(3, 7), .asleepUnspecified),
            watch(date(3, 23), date(4, 7), .asleepCore),
            cycle(date(4, 1), date(4, 5), .asleepUnspecified),
            cycle(date(4, 23), date(5, 7), .inBed),
            watch(date(5, 1), date(5, 2), .awake),
            cycle(date(5, 17), date(5, 18), .asleepUnspecified),
        ]
        let sources = SleepImport.sources(from: samples, calendar: calendar)
        XCTAssertEqual(sources, [
            date(2): [.appleWatch],
            date(3): [.sleepCycle],
            date(4): [.appleWatch, .sleepCycle],
        ])
        XCTAssertEqual(Set(sources.keys), Set(SleepImport.nights(from: samples, calendar: calendar).map(\.date)))
        XCTAssertEqual(SleepImport.sources(from: samples, filter: .appleWatch, calendar: calendar), [
            date(2): [.appleWatch],
            date(4): [.appleWatch],
        ])
        XCTAssertEqual(SleepImport.sources(from: samples, filter: .sleepCycle, calendar: calendar), [
            date(3): [.sleepCycle],
            date(4): [.sleepCycle],
        ])
    }

    func testSourcesFollowSessionWakeAndSortWithoutDuplicates() {
        func sample(_ name: String, productType: String? = nil) -> SleepSample {
            SleepSample(
                start: date(2, 10), end: date(2, 11), stage: .asleepUnspecified,
                sourceName: name, sourceBundleIdentifier: "example.source", productType: productType
            )
        }
        let samples = [
            sample("Z Sleep"), sample("iPhone", productType: "iPhone15,2"), sample("A Sleep"),
            sample("Sleep Cycle"), sample("Sleep Cycle"),
            watch(date(2, 11), date(2, 13), .asleepCore),
        ]
        XCTAssertEqual(SleepImport.sources(from: samples, calendar: calendar), [
            date(3): [.appleWatch, .sleepCycle, .iPhone, .other("A Sleep"), .other("Z Sleep")],
        ])
    }

    func testInBedDoesNotBecomeSleepWhenFilteringSources() {
        let cycleBed = cycle(date(3, 23), date(4, 7), .inBed)
        let watchSleep = watch(date(3, 23, 30), date(4, 6, 30), .asleepCore)

        XCTAssertEqual(SleepImport.nights(from: [cycleBed, watchSleep], calendar: calendar).first?.sleptMinutes, 420)
        let cycleOnly = SleepImport.history(from: [cycleBed, watchSleep], filter: .sleepCycle, calendar: calendar)
        XCTAssertTrue(cycleOnly.nights.isEmpty)
        XCTAssertTrue(cycleOnly.naps.isEmpty)
        XCTAssertTrue(cycleOnly.sources.isEmpty)
    }

    func testSourceFilterRecognizesNamesAndSleepCycleOnWatch() {
        let byName = SleepSample(
            start: date(1), end: date(2), stage: .inBed,
            sourceName: "Sleep Cycle", sourceBundleIdentifier: "example.sleepcycle"
        )
        let watchByName = SleepSample(
            start: date(1), end: date(2), stage: .asleepCore,
            sourceName: "Alex’s Apple Watch", sourceBundleIdentifier: "com.apple.health"
        )
        let unrelated = SleepSample(
            start: date(1), end: date(2), stage: .asleepUnspecified,
            sourceName: "Other", sourceBundleIdentifier: "example.other", productType: "iPhone15,2"
        )
        let cycleOnWatch = cycle(date(1), date(2), .asleepUnspecified)
        let watchByProduct = watch(date(1), date(2), .asleepCore)
        let other = SleepSample(
            start: date(1), end: date(2), stage: .asleepUnspecified,
            sourceName: "Other tracker", sourceBundleIdentifier: "example.other"
        )

        XCTAssertEqual(SleepSourceKind(sample: cycleOnWatch), .sleepCycle)
        XCTAssertEqual(SleepSourceKind(sample: byName), .sleepCycle)
        XCTAssertEqual(SleepSourceKind(sample: watchByProduct), .appleWatch)
        XCTAssertEqual(SleepSourceKind(sample: watchByName), .appleWatch)
        XCTAssertEqual(SleepSourceKind(sample: unrelated), .iPhone)
        XCTAssertEqual(SleepSourceKind(sample: other), .other("Other tracker"))

        XCTAssertTrue(SleepSourceFilter.sleepCycle.includes(byName))
        XCTAssertTrue(SleepSourceFilter.sleepCycle.includes(cycleOnWatch))
        XCTAssertFalse(SleepSourceFilter.appleWatch.includes(cycleOnWatch))
        XCTAssertTrue(SleepSourceFilter.appleWatch.includes(watchByName))
        XCTAssertTrue(SleepSourceFilter.all.includes(unrelated))
        XCTAssertFalse(SleepSourceFilter.appleWatch.includes(unrelated))
        XCTAssertFalse(SleepSourceFilter.sleepCycle.includes(unrelated))
    }

    func testStagesOnBothSidesOfNoonKeepTheirSessionWakeDate() {
        let samples = [
            watch(date(2, 12, 10), date(2, 13), .asleepREM),
            watch(date(2, 9), date(2, 11, 50), .asleepDeep),
        ]
        XCTAssertEqual(SleepImport.nights(from: samples, calendar: calendar), [
            SleepNight(date: date(3), bedtime: date(2, 9), wakeTime: date(2, 13), sleptMinutes: 220),
        ])
    }

    func testInBedRecordThatExtendsPastNoonDoesNotDuplicateNight() {
        let samples = [
            watch(date(2, 9), date(2, 11, 50), .asleepCore),
            cycle(date(2, 8), date(2, 12, 30), .inBed),
        ]
        XCTAssertEqual(SleepImport.nights(from: samples, calendar: calendar), [
            SleepNight(date: date(2), bedtime: date(2, 9), wakeTime: date(2, 11, 50), sleptMinutes: 170),
        ])
    }

    func testSeparateNapsAreCreditedToTheWakeDayAndInvalidIntervalsAreIgnored() {
        let samples = [
            watch(date(1, 15), date(1, 15, 40), .asleepCore),
            watch(date(1, 23), date(2, 7), .asleepCore),
            watch(date(2, 14), date(2, 15, 29), .asleepCore),
            watch(date(3, 6), date(3, 4), .asleepCore),
            watch(date(3, 14), date(3, 15, 30), .asleepCore),
        ]
        let history = SleepImport.history(from: samples, calendar: calendar)
        XCTAssertEqual(history.nights.map(\.date), [date(2)])
        XCTAssertEqual(history.nights.map(\.sleptMinutes), [480])
        XCTAssertEqual(history.nights.first?.bedtime, date(1, 23))
        XCTAssertEqual(history.naps, [date(1): 40, date(2): 89, date(3): 90])
    }

    func testInBedNeverAddsSleepBeforeAfterOrAlongsideAnAsleepRecord() {
        let samples = [
            cycle(date(4, 18), date(4, 20), .inBed),
            cycle(date(3, 8), date(3, 12, 30), .inBed),
            watch(date(3, 8), date(3, 10), .asleepCore),
            cycle(date(1, 10), date(1, 12), .inBed),
            watch(date(1, 8), date(1, 10), .asleepCore),
        ]
        let nights = SleepImport.nights(from: samples, calendar: calendar)
        XCTAssertEqual(nights.map(\.date), [date(3), date(1)])
        XCTAssertEqual(nights.map(\.sleptMinutes), [120, 120])
    }

    func testDSTUsesElapsedTimeAndLocalNoonAsTheBoundary() {
        let samples = [
            watch(date(7, 22, month: 3), date(8, 7, month: 3), .asleepCore),
            watch(date(8, 10, month: 3), date(8, 12, month: 3), .asleepCore),
            watch(date(31, 22, month: 10), date(1, 7, month: 11), .asleepCore),
            watch(date(1, 9, month: 11), date(1, 11, 59, month: 11), .asleepCore),
        ]
        let nights = SleepImport.nights(from: samples, calendar: calendar)
        XCTAssertEqual(nights.map(\.date), [date(1, month: 11), date(9, month: 3), date(8, month: 3)])
        XCTAssertEqual(nights.map(\.sleptMinutes), [600 + 179, 120, 480])
    }

    private func watch(_ start: Date, _ end: Date, _ stage: SleepStage) -> SleepSample {
        SleepSample(
            start: start, end: end, stage: stage,
            sourceName: "Watch", sourceBundleIdentifier: "com.apple.health", productType: "Watch6,18"
        )
    }

    private func cycle(_ start: Date, _ end: Date, _ stage: SleepStage) -> SleepSample {
        SleepSample(
            start: start, end: end, stage: stage,
            sourceName: "Sleep data", sourceBundleIdentifier: "com.lexwarelabs.goodmorning", productType: "Watch6,18"
        )
    }

    private func date(_ day: Int, _ hour: Int = 0, _ minute: Int = 0, month: Int = 1) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: month, day: day, hour: hour, minute: minute))!
    }
}
