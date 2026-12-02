"use client";

import Link from "next/link";
import { EnergyChart, upcomingPhase } from "@/components/energy";
import { Icon } from "@/components/icon";
import { useClock, useSleep } from "@/components/sleep-provider";
import { energySchedule } from "@/lib/schedule";
import { DEBT_NIGHTS, DEFAULT_WAKE, formatDuration, recentNights, sleepDebt, sleepDuration } from "@/lib/sleep";

export function OverviewCards() {
  const { nights, needMinutes, ready } = useSleep();
  const now = useClock();
  const recent = recentNights(nights);
  const last = recent[0];
  const wake = last?.wakeTime ?? DEFAULT_WAKE;
  const debt = sleepDebt(recent.map((night) => ({
    date: night.date, sleptMinutes: sleepDuration(night.bedtime, night.wakeTime),
  })), needMinutes);
  const phase = upcomingPhase(needMinutes, wake, now);
  const schedule = energySchedule(wake, needMinutes);
  const tracked = Math.min(recent.length, DEBT_NIGHTS);

  return (
    <>
      <div className="overview-grid">
        <section className="card debt-card" aria-labelledby="debt-heading">
          <div className="card-top">
            <div><p className="eyebrow">THE LAST 14 NIGHTS</p><h2 id="debt-heading">Sleep debt</h2></div>
            <span className="icon-tile tone-lavender"><Icon name="moon" size={18}/></span>
          </div>
          <div className="gauge">
            <svg className="gauge-svg" aria-hidden="true" viewBox="0 0 280 240">
              <defs>
                <linearGradient id="debt-arc" x1="0" x2="1" y1="1" y2="0">
                  <stop stopColor="#676ce3"/><stop offset=".55" stopColor="#8e9cff"/><stop offset="1" stopColor="#b7dfff"/>
                </linearGradient>
              </defs>
              <circle cx="140" cy="115" r="106" fill="none" stroke="#7687cf" strokeOpacity=".22" strokeDasharray="1 5"/>
              <circle cx="140" cy="115" r="92" fill="none" stroke="#323e73" strokeWidth="10"/>
              <circle cx="140" cy="115" r="92" fill="none" stroke="url(#debt-arc)" strokeWidth="10" strokeLinecap="round" transform="rotate(-90 140 115)"
                pathLength="100" strokeDasharray={`${Math.max(0.01, Math.min(debt / needMinutes, 1) * 100)} 100`}/>
              <circle cx="140" cy="23" r="3" fill="#c4d6ff"/>
              <circle cx="140" cy="115" r="75" fill="none" stroke="#7687cf" strokeOpacity=".19"/>
              <path d="M41 43v12m-6-6h12m187 129v10m-5-5h10" stroke="#a9bbff" strokeOpacity=".63" strokeLinecap="round"/>
              <circle cx="230" cy="42" r="1.5" fill="#a9bbff"/><circle cx="58" cy="193" r="1.5" fill="#a9bbff"/>
            </svg>
            <div className="gauge-readout">
              <strong data-testid="sleep-debt">{formatDuration(debt)}</strong>
              <span>{!ready ? "Loading journal" : debt ? "Below your sleep need" : "No outstanding debt"}</span>
            </div>
          </div>
          <div className="card-foot"><span><span className="status-dot"/>{tracked} of 14 nights tracked</span><span>{formatDuration(needMinutes)} nightly goal</span></div>
        </section>
        <section className="card phase-card">
          <div className="card-top">
            <div><p className="eyebrow">TODAY’S RHYTHM</p><h2>Your next window</h2></div>
            <span className="icon-tile tone-sky"><Icon name="curve" size={19}/></span>
          </div>
          <div className="phase-feature">
            <span className={`icon-tile tone-${phase.color}`}><Icon name={phase.icon} size={21}/></span>
            <p className="eyebrow phase-time" data-testid="next-window">{schedule[phase.key].join(" – ")}</p>
            <h3>{phase.label}</h3>
            <p>{phase.hint}</p>
          </div>
          <Link className="card-foot text-link" href="/schedule" prefetch={false}>View full schedule <Icon name="arrow" size={17}/></Link>
        </section>
      </div>
      <section className="card chart-card compact-chart">
        <div className="chart-header">
          <div><p className="eyebrow">24-HOUR OUTLOOK</p><h2>Energy at a glance</h2></div>
          <span className="tag"><Icon name="sunrise" size={15}/> {wake} wake time</span>
        </div>
        <EnergyChart wake={wake} needMinutes={needMinutes} now={now}/>
      </section>
    </>
  );
}
