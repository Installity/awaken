import type { Metadata } from "next";
import { ScheduleCards } from "@/components/schedule-cards";
import { PageHeading } from "@/components/page-heading";

export const metadata: Metadata = { title: "Energy schedule" };

export default function Schedule() {
  return (
    <>
      <PageHeading eyebrow="DAILY RHYTHM" title="Energy schedule" detail="Plan the day around your natural peaks, slow stretches, and time to rest."/>
      <ScheduleCards/>
    </>
  );
}
