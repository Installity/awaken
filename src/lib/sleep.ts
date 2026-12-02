export const DAY_MINUTES = 24 * 60;
export const DEFAULT_NEED_MINUTES = 8 * 60;
export const DEFAULT_WAKE = "07:00";
export const DEBT_NIGHTS = 14;
export const MIN_NEED_MINUTES = 4 * 60;
export const MAX_NEED_MINUTES = 14 * 60;

export type SleepNight = { date: string; bedtime: string; wakeTime: string };

export function parseTime(time: string): number {
  if (!/^(?:[01]\d|2[0-3]):[0-5]\d$/.test(time)) {
    throw new Error("Enter a valid time.");
  }
  const [hours, minutes] = time.split(":").map(Number);
  return hours * 60 + minutes;
}

export function wrapTime(minutes: number): number {
  return ((minutes % DAY_MINUTES) + DAY_MINUTES) % DAY_MINUTES;
}

export function formatTime(minutes: number): string {
  const wrapped = wrapTime(minutes);
  return [Math.floor(wrapped / 60), wrapped % 60]
    .map((part) => String(part).padStart(2, "0"))
    .join(":");
}

export function formatDuration(minutes: number): string {
  return `${Math.floor(minutes / 60)}h ${minutes % 60}m`;
}

export function sleepDuration(bedtime: string, wakeTime: string): number {
  return wrapTime(parseTime(wakeTime) - parseTime(bedtime));
}

export function recentNights<T extends { date: string }>(
  nights: readonly T[],
): T[] {
  return [...nights].sort((a, b) => b.date.localeCompare(a.date));
}

export function sleepDebt(
  nights: readonly { date: string; sleptMinutes: number }[],
  needMinutes: number,
): number {
  const balance = recentNights(nights)
    .slice(0, DEBT_NIGHTS)
    .reduce((sum, night) => sum + needMinutes - night.sleptMinutes, 0);
  return Math.max(0, balance);
}
