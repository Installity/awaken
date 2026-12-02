import type { Metadata } from "next";
import { Journal } from "@/components/journal";
import { PageHeading } from "@/components/page-heading";

export const metadata: Metadata = { title: "Sleep log" };

export default function Log() {
  return <>
    <PageHeading eyebrow="SLEEP JOURNAL" title="Log your sleep" detail="A minute each morning helps you see what adds up over time."/>
    <Journal/>
  </>;
}
