"use client";

import { useState, type FormEvent } from "react";
import { formatDuration, MAX_NEED_MINUTES, MIN_NEED_MINUTES } from "@/lib/sleep";
import { Icon } from "./icon";
import { useSleep } from "./sleep-provider";

export function Preferences() {
  const { needMinutes, ready, saveNeed } = useSleep();
  const [hours, setHours] = useState<string>();
  const [minutes, setMinutes] = useState<string>();
  const [saving, setSaving] = useState(false);
  const [message, setMessage] = useState("");
  const [error, setError] = useState("");

  async function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    setMessage("");
    setError("");
    const next = Number(hours ?? Math.floor(needMinutes / 60)) * 60 + Number(minutes ?? needMinutes % 60);
    if (!Number.isInteger(next) || next < MIN_NEED_MINUTES || next > MAX_NEED_MINUTES) {
      setError("Set a goal between 4 and 14 hours.");
      return;
    }
    setSaving(true);
    try {
      await saveNeed(next);
      setMessage("Sleep goal updated.");
    } catch {
      setError("Awaken couldn’t save your goal. Try again.");
    } finally {
      setSaving(false);
    }
  }

  return (
    <section className="card form-card">
      <div className="card-top">
        <div><p className="eyebrow">NIGHTLY GOAL</p><h2>Sleep need</h2></div>
        <span className="icon-tile tone-lavender"><Icon name="moon" size={19}/></span>
      </div>
      <p className="form-intro">How much sleep helps you feel rested? Your current goal is <strong>{formatDuration(needMinutes)}</strong>.</p>
      <form onSubmit={submit}>
        <div className="form-row">
          <div><label htmlFor="need-hours">Hours</label><input id="need-hours" data-testid="sleep-need-hours" type="number" inputMode="numeric" min={4} max={14} required value={hours ?? Math.floor(needMinutes / 60)} onChange={(event) => setHours(event.target.value)}/></div>
          <div><label htmlFor="need-minutes">Minutes</label><input id="need-minutes" type="number" inputMode="numeric" min={0} max={59} required value={minutes ?? needMinutes % 60} onChange={(event) => setMinutes(event.target.value)}/></div>
        </div>
        <button className="button w-full justify-center" disabled={!ready || saving}><Icon name="check" size={18}/> Save goal</button>
        <div className="form-feedback">
          {message && <p role="status">{message}</p>}
          {error && <p className="error" role="alert">{error}</p>}
        </div>
      </form>
    </section>
  );
}
