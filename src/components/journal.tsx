"use client";

import { useState, type FormEvent } from "react";
import { formatDuration, recentNights, sleepDuration } from "@/lib/sleep";
import { Icon } from "./icon";
import { useClock, useSleep } from "./sleep-provider";

function dateKey(date: Date) {
  return [date.getFullYear(), date.getMonth() + 1, date.getDate()]
    .map((part) => String(part).padStart(2, "0")).join("-");
}

export function Journal() {
  const { nights, ready, saveNight } = useSleep();
  const now = useClock();
  const today = now ? dateKey(now) : "";
  const [dateInput, setDate] = useState<string>();
  const [bedtime, setBedtime] = useState("23:00");
  const [wakeTime, setWakeTime] = useState("07:00");
  const [saving, setSaving] = useState(false);
  const [message, setMessage] = useState("");
  const [error, setError] = useState("");
  const date = dateInput ?? today;
  const duration = bedtime && wakeTime ? sleepDuration(bedtime, wakeTime) : 0;
  const list = recentNights(nights);

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setMessage("");
    setError("");
    if (!duration) {
      setError("Choose different bedtime and wake times.");
      return;
    }
    setSaving(true);
    try {
      await saveNight({ date, bedtime, wakeTime });
      setMessage("Night saved to your journal.");
    } catch {
      setError("Awaken couldn’t save this night. Try again.");
    } finally {
      setSaving(false);
    }
  }

  return (
    <div className="journal-grid">
      <section className="card form-card">
        <div className="card-top">
          <div><p className="eyebrow">NEW ENTRY</p><h2>Last night</h2></div>
          <span className="icon-tile tone-lavender"><Icon name="moon" size={19}/></span>
        </div>
        <form onSubmit={submit}>
          <label htmlFor="night-date">Wake-up date</label>
          <input id="night-date" data-testid="night-date" type="date" required value={date} max={today || undefined} onChange={(event) => setDate(event.target.value)}/>
          <div className="form-row">
            <div><label htmlFor="bedtime">Bedtime</label><input id="bedtime" data-testid="night-bedtime" type="time" required value={bedtime} onChange={(event) => setBedtime(event.target.value)}/></div>
            <div><label htmlFor="wake-time">Wake time</label><input id="wake-time" data-testid="night-wake" type="time" required value={wakeTime} onChange={(event) => setWakeTime(event.target.value)}/></div>
          </div>
          <div className="duration-preview"><span><Icon name="clock" size={18}/> Total sleep</span><strong>{duration ? formatDuration(duration) : "—"}</strong></div>
          <button className="button w-full justify-center" data-testid="save-night" disabled={!ready || saving}><Icon name="check" size={18}/> Save night</button>
          <div className="form-feedback">
            {message && <p role="status">{message}</p>}
            {error && <p className="error" role="alert">{error}</p>}
          </div>
        </form>
      </section>
      <section aria-labelledby="history-heading">
        <div className="section-heading"><h2 id="history-heading">Recent nights</h2><span>{list.length} {list.length === 1 ? "ENTRY" : "ENTRIES"}</span></div>
        <p className="section-note">One night per wake-up date. Saving the same date replaces that entry.</p>
        <div className="card history-card">
          {!list.length ? <div className="empty-history"><span className="icon-tile tone-sky"><Icon name="book"/></span><p>{ready ? "Your journal starts here." : "Loading your journal…"}</p></div> : (
            <ul>
              {list.map((night) => (
                <li key={night.date} data-testid={`night-${night.date}`}>
                  <span className="icon-tile tone-sky"><Icon name="moon" size={17}/></span>
                  <div><h3>{new Date(`${night.date}T12:00:00`).toLocaleDateString("en-US", { month: "short", day: "numeric", year: "numeric" })}</h3><p>{night.bedtime} – {night.wakeTime}</p></div>
                  <strong>{formatDuration(sleepDuration(night.bedtime, night.wakeTime))}</strong>
                </li>
              ))}
            </ul>
          )}
        </div>
      </section>
    </div>
  );
}
