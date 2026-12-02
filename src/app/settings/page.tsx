import type { Metadata } from "next";
import { Icon } from "@/components/icon";
import { PageHeading } from "@/components/page-heading";
import { Preferences } from "@/components/preferences";

export const metadata: Metadata = { title: "Settings" };

export default function Settings() {
  return (
    <>
      <PageHeading eyebrow="PREFERENCES" title="Make it yours" detail="Set your sleep goal to personalize your debt and energy schedule."/>
      <div className="journal-grid">
        <Preferences/>
        <section className="card form-card privacy-card">
          <span className="icon-tile tone-mint"><Icon name="lock" size={19}/></span>
          <h2>Your journal is personal</h2>
          <p>Awaken stores your nights and preferences in this browser by default. Clearing site data removes the entries saved on this device.</p>
        </section>
      </div>
    </>
  );
}
