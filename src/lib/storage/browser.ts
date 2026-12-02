import { localSleepStorage } from "./local";

export async function browserSleepStorage() {
  const url = process.env.NEXT_PUBLIC_SUPABASE_URL;
  const key = process.env.NEXT_PUBLIC_SUPABASE_ANON_KEY;
  if (url && key) {
    const { supabaseSleepStorage } = await import("./supabase");
    const remote = await supabaseSleepStorage(url, key);
    if (remote) return remote;
  }
  return localSleepStorage(window.localStorage);
}
