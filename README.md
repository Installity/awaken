# Awaken

Awaken is a personal sleep journal. Log bedtime and wake time, see how much sleep you’re missing relative to your goal, and use an estimated daily energy curve to plan your day. No account is needed to start.

## Get started

Use the Node version in `.nvmrc` and the pnpm version in `package.json`.

```sh
pnpm install
pnpm dev
```

- `pnpm lint` and `pnpm typecheck` run the static checks.
- `pnpm build` creates a production build; `pnpm start` serves it.
- `pnpm test` runs the offline unit tests; `pnpm verify` prints the deterministic math fixture as a single JSON line.
- Install Chromium with `pnpm exec playwright install chromium` (add `--with-deps` on Linux if needed), then run `pnpm build && pnpm e2e`. Playwright starts the production server and tests desktop plus two mobile viewport sizes.

## How it works

On the web:

Debt adds each deficit and surplus across your 14 most recent logged nights, then floors the balance at zero. Times are local, and a log’s date is its wake-up date. The schedule uses your latest logged wake time (07:00 if none) and your sleep need (8 hours by default). The curve is a planning estimate, not a measurement.

The app defaults to a browser-local journal. Entries remain in that browser profile until its site data is cleared. The storage interface also has a Supabase adapter. Apply the migration in `supabase/migrations` and supply `NEXT_PUBLIC_SUPABASE_URL` and `NEXT_PUBLIC_SUPABASE_ANON_KEY` to make it available. The adapter runs only in the browser and uses an existing Supabase Auth session; Awaken does not provide sign-in or migrate local entries. Without a session it keeps using local storage. Use only a public anon key; the database policies restrict access to each signed-in user’s own rows. No Supabase credentials, external fonts, or assets are needed to build.

## Native iOS app

Awaken for iPhone and iPad runs on iOS/iPadOS 17 or later. Open `ios/Awaken.xcodeproj` in Xcode 16 or later and select the **Awaken** scheme. To run on your own iPhone, connect and select the device, then in the **Awaken** target’s **Signing & Capabilities** choose your Apple Developer team with automatic signing and change the bundle identifier to one your team owns. The selected team must support the HealthKit capability. No signing team or provisioning profile is committed.

Tap **Connect Apple Health** to grant read access to Sleep. Apple Watch sleep appears once the watch syncs to Apple Health. For Sleep Cycle, enable Apple Health sharing in Sleep Cycle and allow it to write Sleep in Apple Health. In Awaken, select the source in **Settings** and tap **Sync now**, or reopen the app to refresh. If nothing imports, check that sleep appears in Apple Health and that Awaken is allowed to read it. You can always log a night manually; that entry takes precedence over the imported night on the same wake date.

In **Settings**, choose **Automatic (estimated)** or **Manual** sleep need. Use **Calibrate sleep debt** to match another app’s current value, or **Reset to calculated** to remove that adjustment. See [the iOS sleep model](ios/docs/sleep-model.md) for the weighted debt calculation, need estimate, and energy schedule.

Awaken does not send Health data, manual entries or preferences off the device. Health imports read sleep only. A Debug build on the iOS Simulator offers **Load sample Health data** in Settings, which asks separately before writing fictional sessions to the simulator’s Health store.

The Xcode project is checked in. To regenerate it after changing `ios/project.yml`, use XcodeGen (`cd ios && xcodegen generate`). The shared sleep logic can be tested with `swift test --package-path ios/AwakenCore`.

### Home Screen widgets

Open Awaken once, then touch and hold your iPhone’s Home Screen, tap **Edit → Add Widget**, and search for **Awaken**. Pick Small for sleep debt, Medium for a daily energy curve and upcoming windows, or Large for the same forecast with more space and the caffeine cutoff. Tapping a widget opens the matching tab. A widget gets a summary from Awaken, not raw Apple Health records. That summary is visible on your Home Screen; remove the widget if you prefer not to show it there.

For a device build, choose the same team for **Awaken** and **AwakenWidgets**. If you change the app’s bundle identifier, give the widget the same prefix followed by `.widgets`. In **Signing & Capabilities**, register or select the same App Group for both targets, and set the project’s `AWAKEN_APP_GROUP` build setting to that ID (default: `group.com.installity.awaken`). Update `ios/project.yml` as well if you regenerate the project. Apple’s [iOS capability matrix](https://developer.apple.com/help/account/reference/supported-capabilities-ios/) lists App Groups as supported for free Apple Developer accounts (Xcode Personal Teams). Apple’s [App Groups guide](https://developer.apple.com/documentation/xcode/configuring-app-groups) explains registration.

CI builds the embedded widget extension and publishes normal, calibrated, long-value, large-text, and empty PNGs at two dimensions per widget size in the `awaken-widget-previews` artifact. To render them locally on a Mac, run `ios/Scripts/render-widgets.sh <output-directory>`.
