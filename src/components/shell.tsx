import Link from "next/link";
import type { ReactNode } from "react";
import { BrandMark } from "./icon";
import { Navigation } from "./navigation";
import { StorageNotice } from "./sleep-provider";

export function Shell({ children }: { children: ReactNode }) {
  return (
    <div className="shell">
      <aside className="rail">
        <Link className="brand" href="/" prefetch={false}>
          <BrandMark />
          <span>Awaken<small>SLEEP JOURNAL</small></span>
        </Link>
        <Navigation/>
        <div className="rail-note">
          <span className="status-dot"/>
          <span>PERSONAL SLEEP JOURNAL</span>
        </div>
      </aside>
      <main className="workspace">
        <StorageNotice/>
        {children}
      </main>
    </div>
  );
}
