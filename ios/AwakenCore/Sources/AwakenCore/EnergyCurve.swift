public struct EnergyCurve: Sendable {
    public enum Kind: String, Sendable {
        case grogginess, morningLight, morningPeak, afternoonDip, caffeineCutoff
        case eveningPeak, windDown, melatonin, overnight
    }

    public struct Window: Identifiable, Equatable, Sendable {
        public let id: Kind
        public let startOffset: Int
        public let endOffset: Int
        public let anchorOffset: Int
    }

    public struct Point: Equatable, Sendable {
        public let minute: Int
        public let level: Double
    }

    public struct Reading: Equatable, Sendable {
        public let minute: Int
        public let level: Double
        public let window: Window?
        public let isPastCaffeineCutoff: Bool
    }

    public let schedule: EnergySchedule
    public let annotations: [Window]
    private let phases: [Window]
    private let knots: [Point]

    public init(schedule: EnergySchedule) {
        self.schedule = schedule
        let offsets = schedule.offsets

        func window(_ kind: Kind, _ range: EnergySchedule.Window, at anchor: Int? = nil) -> Window {
            Window(id: kind, startOffset: range.startMinute, endOffset: range.endMinute,
                   anchorOffset: anchor ?? (range.startMinute + range.endMinute) / 2)
        }

        func event(_ kind: Kind, at offset: Int) -> Window {
            Window(id: kind, startOffset: offset, endOffset: offset, anchorOffset: offset)
        }

        let grogginess = window(.grogginess, offsets.grogginess)
        let morningPeak = window(.morningPeak, offsets.morningPeak)
        let afternoonDip = window(.afternoonDip, offsets.afternoonDip)
        let eveningPeak = window(.eveningPeak, offsets.eveningPeak)
        let windDown = window(.windDown, offsets.windDown, at: offsets.windDown.startMinute)
        let melatonin = window(.melatonin, offsets.melatonin, at: offsets.melatonin.startMinute)
        let overnight = window(.overnight, .init(startMinute: offsets.melatonin.endMinute, endMinute: SleepMath.dayMinutes))
        phases = [grogginess, morningPeak, afternoonDip, eveningPeak, windDown, melatonin, overnight]
        annotations = [
            window(.morningLight, offsets.morningLight, at: offsets.morningLight.startMinute),
            grogginess, morningPeak, afternoonDip, event(.caffeineCutoff, at: offsets.caffeineCutoff),
            eveningPeak, windDown, melatonin
        ]

        var points = [
            Point(minute: 0, level: 0.22),
            Point(minute: morningPeak.anchorOffset, level: 0.97),
            Point(minute: afternoonDip.anchorOffset, level: 0.26),
            Point(minute: eveningPeak.anchorOffset, level: 0.82)
        ]
        // An early bedtime can overlap the evening peak. Keep each peak at its scheduled anchor.
        if windDown.startOffset > eveningPeak.anchorOffset {
            points.append(Point(minute: windDown.startOffset, level: 0.39))
        }
        if offsets.bedtime > eveningPeak.anchorOffset {
            points.append(Point(minute: offsets.bedtime, level: 0.13))
        }
        points.append(Point(minute: overnight.anchorOffset, level: 0.08))
        points.append(Point(minute: SleepMath.dayMinutes, level: 0.22))
        knots = points
    }

    public func energy(at minute: Int) -> Double {
        let elapsed = offset(for: minute)
        for (start, end) in zip(knots, knots.dropFirst()) where elapsed <= end.minute {
            let t = Double(elapsed - start.minute) / Double(end.minute - start.minute)
            return start.level + (end.level - start.level) * t * t * (3 - 2 * t)
        }
        return knots[0].level
    }

    /// Samples a civil day from midnight to midnight, including every curve extremum.
    public func samples(every step: Int = 5) -> [Point] {
        let day = SleepMath.dayMinutes
        var minutes = Set(stride(from: 0, to: day, by: max(1, step)))
        minutes.insert(day)
        minutes.formUnion(knots.map { minute(of: $0.minute) })
        return minutes.sorted().map { Point(minute: $0, level: energy(at: $0)) }
    }

    public func minute(of offset: Int) -> Int {
        SleepMath.wrapTime(schedule.wakeMinutes + offset)
    }

    public func currentWindow(at minute: Int) -> Window? {
        let elapsed = offset(for: minute)
        // Morning light and cutoff are reminders; wind-down and sleep take priority over daytime windows.
        return phases.last { $0.startOffset <= elapsed && elapsed < $0.endOffset }
    }

    public func reading(at minute: Int) -> Reading {
        Reading(minute: SleepMath.wrapTime(minute), level: energy(at: minute),
                window: currentWindow(at: minute),
                isPastCaffeineCutoff: offset(for: minute) > schedule.offsets.caffeineCutoff)
    }

    public func nextWindow(after minute: Int) -> Window {
        let elapsed = offset(for: minute)
        return phases.filter { $0.startOffset > elapsed }.min { $0.startOffset < $1.startOffset }
            ?? phases[0]
    }

    private func offset(for minute: Int) -> Int {
        SleepMath.wrapTime(SleepMath.wrapTime(minute) - schedule.wakeMinutes)
    }
}
