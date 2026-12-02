import { DEFAULT_NEED_MINUTES } from "../sleep";
import type { SleepData, SleepStorage } from "./types";

const KEY = "awaken.sleep.v1";

export function localSleepStorage(storage: Storage): SleepStorage {
  const read = (): SleepData => {
    const saved = storage.getItem(KEY);
    return saved ? JSON.parse(saved) : { needMinutes: DEFAULT_NEED_MINUTES, nights: [] };
  };
  const write = (data: SleepData) => storage.setItem(KEY, JSON.stringify(data));

  return {
    async read() {
      return read();
    },
    async saveNight(night) {
      const data = read();
      write({ ...data, nights: [...data.nights.filter(({ date }) => date !== night.date), night] });
    },
    async saveNeed(needMinutes) {
      write({ ...read(), needMinutes });
    },
  };
}
