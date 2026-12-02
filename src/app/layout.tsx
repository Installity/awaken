import type { Metadata, Viewport } from "next";
import type { ReactNode } from "react";
import { Shell } from "@/components/shell";
import { SleepProvider } from "@/components/sleep-provider";
import "./globals.css";

export const metadata: Metadata = {
  appleWebApp: { capable: true, title: "Awaken", statusBarStyle: "black-translucent" },
  title: { default: "Awaken — Sleep journal", template: "%s · Awaken" },
  description: "A personal journal for your sleep balance and daily energy rhythm.",
};

export const viewport: Viewport = {
  width: "device-width",
  initialScale: 1,
  viewportFit: "cover",
  themeColor: "#0c1022",
};

export default function RootLayout({ children }: { children: ReactNode }) {
  return <html lang="en"><body><SleepProvider><Shell>{children}</Shell></SleepProvider></body></html>;
}
