create table public.profiles (
  id uuid primary key references auth.users (id) on delete cascade default auth.uid(),
  sleep_need_minutes integer not null default 480 check (sleep_need_minutes between 240 and 840)
);

create table public.sleep_logs (
  user_id uuid not null references auth.users (id) on delete cascade default auth.uid(),
  date date not null,
  bedtime time not null,
  wake_time time not null,
  primary key (user_id, date),
  check (bedtime <> wake_time)
);

alter table public.profiles enable row level security;
alter table public.sleep_logs enable row level security;

grant select, insert, update on public.profiles, public.sleep_logs to authenticated;

create policy "Owners manage their profile"
  on public.profiles for all to authenticated
  using ((select auth.uid()) = id)
  with check ((select auth.uid()) = id);

create policy "Owners manage their sleep logs"
  on public.sleep_logs for all to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);
