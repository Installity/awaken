import Link from "next/link";
import { Icon } from "@/components/icon";
import { OverviewCards } from "@/components/overview-cards";
import { PageHeading } from "@/components/page-heading";

export default function Overview() {
  return (
    <>
      <PageHeading
        eyebrow="DAILY OVERVIEW"
        title="Your sleep, in focus."
        detail="See how your nights add up and find the rhythm of your day."
        action={<Link className="button" href="/log" prefetch={false}><Icon name="plus" size={18}/>Log a night</Link>}
      />
      <OverviewCards/>
    </>
  );
}
