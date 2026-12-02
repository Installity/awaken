import AwakenCore
import Foundation

struct ManualSleepEntry: Codable {
    struct WakeDay: Codable, Hashable {
        let year: Int
        let month: Int
        let day: Int

        init?(_ date: Date, calendar: Calendar) {
            let components = calendar.dateComponents([.year, .month, .day], from: date)
            guard let year = components.year, let month = components.month, let day = components.day
            else { return nil }
            self.year = year
            self.month = month
            self.day = day
        }

        func date(in calendar: Calendar) -> Date? {
            calendar.date(from: DateComponents(year: year, month: month, day: day))
                .map { calendar.startOfDay(for: $0) }
        }
    }

    let wakeDay: WakeDay
    let bedtimeMinutes: Int
    let wakeMinutes: Int

    func night(in calendar: Calendar) -> SleepNight? {
        guard let date = wakeDay.date(in: calendar),
              (0..<SleepMath.dayMinutes).contains(bedtimeMinutes),
              (0..<SleepMath.dayMinutes).contains(wakeMinutes),
              bedtimeMinutes != wakeMinutes
        else { return nil }

        let bedtimeDay: Date
        if bedtimeMinutes > wakeMinutes {
            guard let previous = calendar.date(byAdding: .day, value: -1, to: date) else { return nil }
            bedtimeDay = previous
        } else {
            bedtimeDay = date
        }
        guard let bedtime = clockTime(bedtimeMinutes, on: bedtimeDay, calendar: calendar),
              let wake = clockTime(wakeMinutes, on: date, calendar: calendar)
        else { return nil }

        return SleepNight(
            date: date,
            bedtime: bedtime,
            wakeTime: wake,
            sleptMinutes: SleepMath.sleepDuration(bedtimeMinutes: bedtimeMinutes, wakeMinutes: wakeMinutes)
        )
    }

    private func clockTime(_ minutes: Int, on day: Date, calendar: Calendar) -> Date? {
        calendar.date(
            bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: day,
            matchingPolicy: .nextTimePreservingSmallerComponents
        )
    }
}

struct LocalSleepJournal {
    let overrideURL: URL?

    func load() throws -> [ManualSleepEntry] {
        do {
            return try JSONDecoder().decode([ManualSleepEntry].self, from: Data(contentsOf: fileURL()))
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile || error.code == .fileNoSuchFile {
            return []
        }
    }

    func save(_ entries: [ManualSleepEntry]) throws {
        let file = try fileURL()
        var folder = file.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var resources = URLResourceValues()
        resources.isExcludedFromBackup = true
        try folder.setResourceValues(resources)
        try JSONEncoder().encode(entries).write(to: file, options: [.atomic, .completeFileProtection])
    }

    private func fileURL() throws -> URL {
        if let overrideURL { return overrideURL }
        return try FileManager.default.url(
            for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: false
        ).appendingPathComponent("Awaken", isDirectory: true)
            .appendingPathComponent("manual-sleep.json")
    }
}
