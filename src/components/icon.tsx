import type { ReactNode } from "react";

const icons: Record<string, ReactNode> = {
  moon: <path d="M20.7 15a8.7 8.7 0 0 1-11.8-11.8A8.7 8.7 0 1 0 20.7 15Z" />,
  dashboard: <><rect x="3.5" y="3.5" width="7" height="7" rx="1.5"/><rect x="13.5" y="3.5" width="7" height="7" rx="1.5"/><rect x="3.5" y="13.5" width="7" height="7" rx="1.5"/><rect x="13.5" y="13.5" width="7" height="7" rx="1.5"/></>,
  book: <><rect x="5" y="3.5" width="14" height="17" rx="2"/><path d="M9 3.5v17m3-12h4m-4 4h4"/></>,
  curve: <path d="M3 18c4.5 0 4.5-12 9-12s4.5 7 9 7"/>,
  settings: <><path d="M4 7h16M4 17h16"/><circle cx="9" cy="7" r="2.5" fill="currentColor" stroke="none"/><circle cx="15" cy="17" r="2.5" fill="currentColor" stroke="none"/></>,
  plus: <path d="M12 5v14M5 12h14"/>,
  arrow: <path d="M4 12h15m-6-6 6 6-6 6"/>,
  sun: <><circle cx="12" cy="12" r="4"/><path d="M12 2v2m0 16v2M2 12h2m16 0h2M5 5l1.5 1.5m11 11L19 19M19 5l-1.5 1.5m-11 11L5 19"/></>,
  sunrise: <><path d="M2 18h20M5 21h14M6 15a6 6 0 0 1 12 0M12 3v3M4 7l2 2m14-2-2 2"/></>,
  sunset: <><path d="M2 18h20M5 21h14M6 15a6 6 0 0 1 12 0M12 3v5m-2-2 2 2 2-2"/></>,
  spark: <path d="M12 2.5c0 6.1 3.4 9.5 9.5 9.5-6.1 0-9.5 3.4-9.5 9.5 0-6.1-3.4-9.5-9.5-9.5 6.1 0 9.5-3.4 9.5-9.5Z"/>,
  coffee: <><path d="M4 8h13v5a5 5 0 0 1-5 5H9a5 5 0 0 1-5-5V8Zm13 1h1.5a2.5 2.5 0 0 1 0 5H17M3 21h17M8 3v2m5-2v2"/></>,
  clock: <><circle cx="12" cy="12" r="8.5"/><path d="M12 7v5l3 2"/></>,
  lock: <><rect x="5.5" y="10.5" width="13" height="10" rx="2"/><path d="M8 10.5V7a4 4 0 0 1 8 0v3.5m-4 4v2"/></>,
  check: <path d="m5 12 4 4 10-10"/>,
};

export function Icon({ name, size = 20 }: { name: keyof typeof icons; size?: number }) {
  return <svg aria-hidden="true" width={size} height={size} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.55" strokeLinecap="round" strokeLinejoin="round">{icons[name]}</svg>;
}

export function BrandMark() {
  return (
    <svg aria-hidden="true" width="38" height="38" viewBox="0 0 38 38" fill="none">
      <rect width="38" height="38" rx="12" fill="#242E60"/>
      <path d="M12 25a9 9 0 0 1 11-14 8 8 0 0 0 4 14 9 9 0 0 1-15 0Z" fill="#A8BCFF"/>
      <path d="M27 8v7m-3.5-3.5h7" stroke="#DAE7FF" strokeWidth="1.1" strokeLinecap="round"/>
    </svg>
  );
}
