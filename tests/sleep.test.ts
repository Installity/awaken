import { describe, expect, it } from "vitest";
import { energySchedule } from "../src/lib/schedule";
import { formatDuration, sleepDebt, sleepDuration } from "../src/lib/sleep";

const night = (day: number, hours: number) => ({
  date: `2026-01-${String(day).padStart(2, "0")}`,
  sleptMinutes: hours * 60,
});

describe("sleep math", () => {
  it("derives the duration of overnight and same-day sleep", () => {
    expect(sleepDuration("23:30", "07:00")).toBe(450);
    expect(sleepDuration("02:15", "09:00")).toBe(405);
  });

  it("uses surplus nights to offset deficits", () => {
    expect(sleepDebt([night(1, 6), night(2, 8.5)], 480)).toBe(90);
  });

  it("counts the 14 newest nights by date without changing the input order", () => {
    const logs = [night(15, 7), night(1, 3), ...Array.from({ length: 13 }, (_, i) => night(i + 2, 7))];
    expect(sleepDebt(logs, 480)).toBe(14 * 60);
    expect(logs[0]).toEqual(night(15, 7));
  });

  it("floors the balance at zero, including for an empty log", () => {
    expect(formatDuration(sleepDebt([night(1, 9), night(2, 8)], 480))).toBe("0h 0m");
    expect(sleepDebt([], 480)).toBe(0);
  });
});

describe("energy schedule", () => {
  it("derives every window and cutoff from wake time and need", () => {
    expect(energySchedule("07:00", 480)).toEqual({
      grogginess: ["07:00", "08:30"],
      morningPeak: ["09:00", "12:00"],
      afternoonDip: ["14:00", "16:00"],
      eveningPeak: ["17:00", "19:00"],
      windDown: ["22:00", "23:00"],
      caffeineCutoff: "15:00",
      morningLight: ["07:00", "07:30"],
      bedtime: "23:00",
    });
  });

  it("wraps both an energy window and a bedtime past midnight", () => {
    const schedule = energySchedule("22:45", 450);
    expect(schedule.grogginess).toEqual(["22:45", "00:15"]);
    expect(schedule.morningPeak).toEqual(["00:45", "03:45"]);
    expect(schedule.windDown).toEqual(["14:15", "15:15"]);
    expect(energySchedule("09:00", 450).bedtime).toBe("01:30");
  });
});
