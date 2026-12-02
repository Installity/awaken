"use client";

import { EnergyChart, WindowList } from "@/components/energy";
import { Icon } from "@/components/icon";
import { useClock, useSleep } from "@/components/sleep-provider";
import { energySchedule } from "@/lib/schedule";
import { DEFAULT_WAKE, recentNights } from "@/lib/sleep";

export function ScheduleCards() {
  const { nights, needMinutes } = useSleep();
  const now = useClock();
  const latest = recentNights(nights)[0];
  const wake = latest?.wakeTime ?? DEFAULT_WAKE;
  const { bedtime } = energySchedule(wake, needMinutes);

  return (
    <>
      <section className="card chart-card">
        <div className="chart-header">
          <div><p className="eyebrow">WAKE TO WAKE</p><h2>Your 24-hour curve</h2></div>
          <div className="chart-tags">
            <span className="tag"><Icon name="sunrise" size={15}/> {wake} wake</span>
            <span className="tag" data-testid="schedule-bedtime"><Icon name="moon" size={15}/> {bedtime} bed</span>
          </div>
        </div>
        <EnergyChart wake={wake} needMinutes={needMinutes} now={now}/>
        <p className="chart-note">{latest ? "Based on your latest logged wake time." : "Using the default 07:00 wake time."} Times are local, in 24-hour format.</p>
      </section>
      <section className="schedule-windows" aria-labelledby="windows-title">
        <div className="section-heading"><h2 id="windows-title">Daily windows</h2><span>ESTIMATED TIMING</span></div>
        <WindowList wake={wake} needMinutes={needMinutes} now={now}/>
      </section>
    </>
  );
}
