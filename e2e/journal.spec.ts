import { expect, test } from "@playwright/test";

test("logging a night updates the schedule and sleep debt", async ({ page }, { project }) => {
  await page.clock.setFixedTime(new Date("2026-06-12T07:50:00Z"));

  const noOverflow = () => expect.poll(() => page.evaluate(() =>
    document.documentElement.scrollWidth <= document.documentElement.clientWidth,
  )).toBe(true);

  await page.goto("/log");
  if (project.name !== "desktop") {
    const width = Number(project.name.split("-")[1]);
    expect(await page.evaluate(() => [innerWidth, innerHeight])).toEqual([width, width === 375 ? 812 : 844]);
  }
  await expect(page.getByTestId("save-night")).toBeEnabled();
  await page.getByTestId("night-date").fill("2026-06-12");
  await page.getByTestId("night-bedtime").fill("23:30");
  await page.getByTestId("night-wake").fill("06:15");
  await page.getByTestId("save-night").click();
  await expect(page.getByRole("status")).toHaveText("Night saved to your journal.");
  await expect(page.getByTestId("night-2026-06-12")).toContainText("6h 45m");
  await noOverflow();

  await page.getByRole("link", { name: "Schedule", exact: true }).click();
  for (const [name, time] of Object.entries({
    grogginess: "06:15 – 07:45",
    morningLight: "06:15 – 06:45",
    morningPeak: "08:15 – 11:15",
    afternoonDip: "13:15 – 15:15",
    eveningPeak: "16:15 – 18:15",
    caffeineCutoff: "14:15",
    windDown: "21:15 – 22:15",
  })) {
    await expect(page.getByTestId(`window-${name}`)).toHaveText(time);
  }
  await expect(page.getByTestId("schedule-bedtime")).toHaveText("22:15 bed");
  await noOverflow();
  if (project.name !== "desktop") {
    await page.evaluate(() => window.scrollTo(0, document.documentElement.scrollHeight));
    const windDown = await page.getByTestId("window-windDown").boundingBox();
    const nav = await page.getByRole("navigation", { name: "Main navigation" }).boundingBox();
    expect(windDown!.y + windDown!.height).toBeLessThan(nav!.y);
  }

  await page.getByRole("link", { name: "Overview" }).click();
  await expect(page.getByTestId("sleep-debt")).toHaveText("1h 15m");
  await expect(page.getByTestId("next-window")).toHaveText("08:15 – 11:15");
  await noOverflow();

  await page.reload();
  await expect(page.getByTestId("sleep-debt")).toHaveText("1h 15m");
  await page.getByRole("link", { name: "Settings" }).click();
  await expect(page.getByTestId("sleep-need-hours")).toHaveValue("8");
  await noOverflow();
  await page.getByTestId("sleep-need-hours").fill("7");
  await page.getByRole("button", { name: "Save goal" }).click();
  await expect(page.getByRole("status")).toHaveText("Sleep goal updated.");
  await page.getByRole("link", { name: "Overview" }).click();
  await expect(page.getByTestId("sleep-debt")).toHaveText("0h 15m");
});
