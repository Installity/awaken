import { DAY_MINUTES, formatTime, parseTime } from "./sleep";

export function scheduleOffsets(needMinutes: number) {
  const bedtime = DAY_MINUTES - needMinutes;
  return {
    grogginess: [0, 90],
    morningPeak: [120, 300],
    afternoonDip: [420, 540],
    eveningPeak: [600, 720],
    windDown: [bedtime - 60, bedtime],
    caffeineCutoff: bedtime - 480,
    morningLight: [0, 30],
    bedtime,
  } as const;
}

export function energySchedule(wakeTime: string, needMinutes: number) {
  const wake = parseTime(wakeTime);
  const offsets = scheduleOffsets(needMinutes);
  const time = (offset: number) => formatTime(wake + offset);
  const range = ([start, end]: readonly [number, number]) => [time(start), time(end)];

  return {
    grogginess: range(offsets.grogginess),
    morningPeak: range(offsets.morningPeak),
    afternoonDip: range(offsets.afternoonDip),
    eveningPeak: range(offsets.eveningPeak),
    windDown: range(offsets.windDown),
    caffeineCutoff: time(offsets.caffeineCutoff),
    morningLight: range(offsets.morningLight),
    bedtime: time(offsets.bedtime),
  };
}
