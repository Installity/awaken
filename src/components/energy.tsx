"use client";

import { useId } from "react";
import { scheduleOffsets } from "@/lib/schedule";
import { DAY_MINUTES, formatTime, parseTime, wrapTime } from "@/lib/sleep";
import { Icon } from "./icon";

export const windows = [
  { key: "grogginess", label: "Grogginess", icon: "sunrise", color: "lavender", hint: "Ease into your day before taking on anything demanding." },
  { key: "morningLight", label: "Morning light", icon: "sun", color: "gold", hint: "Step outside or find a bright spot early in your day." },
  { key: "morningPeak", label: "Morning peak", icon: "spark", color: "sky", hint: "Save this stretch for work that needs your full attention." },
  { key: "afternoonDip", label: "Afternoon dip", icon: "curve", color: "rose", hint: "Switch to lighter tasks or take a short break." },
  { key: "caffeineCutoff", label: "Caffeine cutoff", icon: "coffee", color: "gold", hint: "Switch to decaf from here to protect your evening." },
  { key: "eveningPeak", label: "Evening peak", icon: "spark", color: "mint", hint: "A second lift, well suited to movement or creative work." },
  { key: "windDown", label: "Wind-down", icon: "moon", color: "lavender", hint: "Dim the lights and make room for a slower finish." },
] as const;

type Window = (typeof windows)[number];
type Phase = Exclude<Window, { key: "caffeineCutoff" } | { key: "morningLight" }>;
const phases = windows.filter((window): window is Phase => window.key !== "caffeineCutoff" && window.key !== "morningLight");

export function upcomingPhase(needMinutes: number, wake: string, now?: Date) {
  const offsets = scheduleOffsets(needMinutes);
  const elapsed = now ? wrapTime(now.getHours() * 60 + now.getMinutes() - parseTime(wake)) : -1;
  const sorted = [...phases].sort((a, b) => offsets[a.key][0] - offsets[b.key][0]);
  return sorted.find(({ key }) => elapsed < offsets[key][0]) ?? sorted[0];
}

export function EnergyChart({ wake, needMinutes, now }: { wake: string; needMinutes: number; now?: Date }) {
  const id = useId();
  const base = parseTime(wake);
  const offsets = scheduleOffsets(needMinutes);
  const points = [
    [0, 145], [75, 131], [215, 42], [305, 63], [480, 131],
    [660, 65], [775, 88], [1010, 174], [1210, 184], [1440, 145],
  ];
  const x = (minute: number) => minute * 900 / DAY_MINUTES;
  const curve = points.slice(1).reduce((path, [end, rest], i) => {
    const [start, rise] = points[i];
    const step = (x(end) - x(start)) / 3;
    return `${path} C ${x(start) + step} ${rise}, ${x(end) - step} ${rest}, ${x(end)} ${rest}`;
  }, `M 0 ${points[0][1]}`);
  const elapsed = now ? wrapTime(now.getHours() * 60 + now.getMinutes() - base) : 0;
  const segment = points.findIndex(([minute]) => minute > elapsed);
  const [start, rise] = points[segment - 1];
  const [end, rest] = points[segment];
  const progress = (elapsed - start) / (end - start);
  const nowY = rise + (rest - rise) * progress ** 2 * (3 - 2 * progress);

  return (
    <div className="energy-chart" data-testid="energy-chart">
      <div className="chart-plot">
        <svg viewBox="0 0 900 200" preserveAspectRatio="none" role="img" aria-label="Estimated energy over 24 hours starting at wake time">
          <defs>
            <linearGradient id={`${id}-area`} x1="0" y1="0" x2="0" y2="1">
              <stop stopColor="#8b9cff" stopOpacity=".27"/><stop offset="1" stopColor="#8b9cff" stopOpacity="0"/>
            </linearGradient>
            <linearGradient id={`${id}-line`}>
              <stop stopColor="#a4a6ff"/><stop offset=".35" stopColor="#99ceff"/><stop offset=".75" stopColor="#91c7eb"/><stop offset="1" stopColor="#7485c2"/>
            </linearGradient>
          </defs>
          {[40, 90, 140, 190].map((y) => <path key={y} d={`M 0 ${y} H 900`} className="chart-grid" vectorEffect="non-scaling-stroke"/>)}
          {[0, 4, 8, 12, 16, 20, 24].map((h) => <path key={h} d={`M ${x(h * 60)} 0 V 198`} className="chart-grid" vectorEffect="non-scaling-stroke"/>)}
          {phases.map(({ key, color }) => {
            const [low, high] = offsets[key];
            return <rect key={key} x={x(low)} width={x(high - low)} height="198" rx="3" className={`tone-${color} chart-band`}/>;
          })}
          <rect width={x(offsets.morningLight[1])} y="192" height="6" rx="2" className="tone-gold chart-light"/>
          <path d={`M ${x(offsets.caffeineCutoff)} 0 V 198`} className="chart-cutoff" vectorEffect="non-scaling-stroke"/>
          <path d={`${curve} L 900 199 H 0 Z`} fill={`url(#${id}-area)`}/>
          <path d={curve} fill="none" stroke={`url(#${id}-line)`} strokeWidth="2.5" vectorEffect="non-scaling-stroke"/>
          {now && <path d={`M ${x(elapsed)} 1 V 198`} stroke="#d9e2ff" strokeOpacity=".7" strokeDasharray="4 5" vectorEffect="non-scaling-stroke"/>}
        </svg>
        {now && <>
          <span className="chart-now" style={{ left: `${Math.max(5, Math.min(95, elapsed / DAY_MINUTES * 100))}%` }}>NOW</span>
          <span className="chart-marker" style={{ left: `${elapsed / DAY_MINUTES * 100}%`, top: `${nowY / 2}%` }}/>
        </>}
      </div>
      <div className="chart-ticks" aria-hidden="true">
        {[0, 4, 8, 12, 16, 20, 24].map((hours) => <span key={hours}>{formatTime(base + hours * 60)}</span>)}
      </div>
    </div>
  );
}

export function WindowList({ wake, needMinutes, now }: { wake: string; needMinutes: number; now?: Date }) {
  const offsets = scheduleOffsets(needMinutes);
  const base = parseTime(wake);
  const elapsed = now ? wrapTime(now.getHours() * 60 + now.getMinutes() - base) : -1;
  function startsAt({ key }: Window) {
    return key === "caffeineCutoff" ? offsets[key] : offsets[key][0];
  }

  return (
    <ul className="window-list">
      {[...windows].sort((a, b) => startsAt(a) - startsAt(b)).map(({ key, label, hint, icon, color }) => {
        const offset = offsets[key];
        const end = typeof offset === "number" ? null : offset[1];
        const start = typeof offset === "number" ? offset : offset[0];
        const active = elapsed >= start && end !== null && elapsed < end;
        return (
          <li className="card window-item" key={key}>
            <span className={`icon-tile tone-${color}`}><Icon name={icon} size={18}/></span>
            <div><h3>{label}{active && <span className="live-label">Now</span>}</h3><p>{hint}</p></div>
            <span className={`window-time tone-${color}`} data-testid={`window-${key}`}>
              {formatTime(base + start)}{end !== null && ` – ${formatTime(base + end)}`}
            </span>
          </li>
        );
      })}
    </ul>
  );
}
