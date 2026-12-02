"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { Icon } from "./icon";

const tabs = [
  { href: "/", icon: "dashboard", label: "Overview" },
  { href: "/log", icon: "book", label: "Sleep log" },
  { href: "/schedule", icon: "curve", label: "Schedule" },
  { href: "/settings", icon: "settings", label: "Settings" },
] as const;

export function Navigation() {
  const path = usePathname();

  return (
    <nav className="tabs" aria-label="Main navigation">
      <p className="rail-label">WORKSPACE</p>
      {tabs.map(({ href, icon, label }) => (
        <Link key={href} href={href} prefetch={false} aria-current={path === href ? "page" : undefined}>
          <Icon name={icon} />
          <span>{label}</span>
        </Link>
      ))}
    </nav>
  );
}
