import { createClient } from "@supabase/supabase-js";
import { DEFAULT_NEED_MINUTES } from "../sleep";
import type { SleepStorage } from "./types";

export async function supabaseSleepStorage(url: string, key: string): Promise<SleepStorage | null> {
  const client = createClient(url, key);
  const { data, error } = await client.auth.getSession();
  if (error) throw error;
  if (!data.session) return null;
  const userId = data.session.user.id;

  return {
    async read() {
      const [profile, logs] = await Promise.all([
        client.from("profiles").select("sleep_need_minutes").eq("id", userId).maybeSingle(),
        client.from("sleep_logs").select("date, bedtime, wake_time").eq("user_id", userId),
      ]);
      if (profile.error) throw profile.error;
      if (logs.error) throw logs.error;
      return {
        needMinutes: profile.data?.sleep_need_minutes ?? DEFAULT_NEED_MINUTES,
        nights: logs.data.map(({ date, bedtime, wake_time }) => ({
          date,
          bedtime: bedtime.slice(0, 5),
          wakeTime: wake_time.slice(0, 5),
        })),
      };
    },
    async saveNight({ date, bedtime, wakeTime }) {
      const { error } = await client.from("sleep_logs").upsert({
        user_id: userId, date, bedtime, wake_time: wakeTime,
      });
      if (error) throw error;
    },
    async saveNeed(needMinutes) {
      const { error } = await client.from("profiles").upsert({
        id: userId, sleep_need_minutes: needMinutes,
      });
      if (error) throw error;
    },
  };
}
