import type { SleepNight } from "../sleep";

export type SleepData = {
  needMinutes: number;
  nights: SleepNight[];
};

export interface SleepStorage {
  read(): Promise<SleepData>;
  saveNight(night: SleepNight): Promise<void>;
  saveNeed(needMinutes: number): Promise<void>;
}
