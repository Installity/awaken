"use client";

import { createContext, useContext, useEffect, useState, type ReactNode } from "react";
import { DEFAULT_NEED_MINUTES, type SleepNight } from "@/lib/sleep";
import { browserSleepStorage } from "@/lib/storage/browser";
import type { SleepData, SleepStorage } from "@/lib/storage/types";

type SleepContextValue = SleepData & {
  ready: boolean;
  error: string;
  saveNight: (night: SleepNight) => Promise<void>;
  saveNeed: (needMinutes: number) => Promise<void>;
};

const SleepContext = createContext<SleepContextValue | null>(null);

export function SleepProvider({ children }: { children: ReactNode }) {
  const [data, setData] = useState<SleepData>({ needMinutes: DEFAULT_NEED_MINUTES, nights: [] });
  const [storage, setStorage] = useState<SleepStorage>();
  const [error, setError] = useState("");

  useEffect(() => {
    let cancelled = false;
    seed();
    async function seed() {
      try {
        const adapter = await browserSleepStorage();
        const saved = await adapter.read();
        if (!cancelled) {
          setData(saved);
          setStorage(adapter);
        }
      } catch {
        if (!cancelled) setError("Awaken couldn’t load your sleep data. Check that storage is available and reload.");
      }
    }
    return () => { cancelled = true; };
  }, []);

  async function saveNight(night: SleepNight) {
    if (!storage) return;
    await storage.saveNight(night);
    setData((previous) => ({
      ...previous,
      nights: [...previous.nights.filter(({ date }) => date !== night.date), night],
    }));
  }

  async function saveNeed(needMinutes: number) {
    if (!storage) return;
    await storage.saveNeed(needMinutes);
    setData((previous) => ({ ...previous, needMinutes }));
  }

  return <SleepContext.Provider value={{ ...data, ready: Boolean(storage), error, saveNight, saveNeed }}>{children}</SleepContext.Provider>;
}

export function useSleep() {
  const data = useContext(SleepContext);
  if (!data) throw new Error("SleepProvider is missing.");
  return data;
}

export function useClock() {
  const [now, setNow] = useState<Date>();
  useEffect(() => {
    const tick = () => setNow(new Date());
    tick();
    const timer = window.setInterval(tick, 15_000);
    return () => window.clearInterval(timer);
  }, []);
  return now;
}

export function StorageNotice() {
  const { error } = useSleep();
  return error ? <p className="notice" role="alert">{error}</p> : null;
}
