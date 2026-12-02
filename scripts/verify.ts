import { energySchedule } from "../src/lib/schedule";
import { DEFAULT_NEED_MINUTES, formatDuration, sleepDebt } from "../src/lib/sleep";

const nights = [7, 7, 6, 8, 9, 5.5, 7.5, 8, 6, 7, 8, 6.5, 7, 7].map((hours, index) => ({
  date: `2026-01-${String(index + 1).padStart(2, "0")}`,
  sleptMinutes: hours * 60,
}));
const sleepDebtMinutes = sleepDebt(nights, DEFAULT_NEED_MINUTES);
console.log(JSON.stringify({
  sleepDebtMinutes,
  sleepDebt: formatDuration(sleepDebtMinutes),
  schedule: energySchedule("07:00", DEFAULT_NEED_MINUTES),
}));
