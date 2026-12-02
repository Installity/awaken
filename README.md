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

Debt adds each deficit and surplus across your 14 most recent logged nights, then floors the balance at zero. Times are local, and a log’s date is its wake-up date. The schedule uses your latest logged wake time (07:00 if none) and your sleep need (8 hours by default). The curve is a planning estimate, not a measurement.

The app defaults to a browser-local journal. Entries remain in that browser profile until its site data is cleared. The storage interface also has a Supabase adapter. Apply the migration in `supabase/migrations` and supply `NEXT_PUBLIC_SUPABASE_URL` and `NEXT_PUBLIC_SUPABASE_ANON_KEY` to make it available. The adapter runs only in the browser and uses an existing Supabase Auth session; Awaken does not provide sign-in or migrate local entries. Without a session it keeps using local storage. Use only a public anon key; the database policies restrict access to each signed-in user’s own rows. No Supabase credentials, external fonts, or assets are needed to build.
