-- Shared custom wallpaper state for the fixed OURS direct-chat pair.
create table if not exists public.ours_direct_chat_wallpapers (
  conversation_id text primary key,
  participant_a uuid not null references auth.users(id) on delete cascade,
  participant_b uuid not null references auth.users(id) on delete cascade,
  wallpaper_path text,
  settings jsonb not null default '{}'::jsonb,
  changed_by uuid references auth.users(id) on delete set null,
  changed_at timestamptz not null default now(),
  constraint ours_direct_chat_wallpapers_distinct_participants check (participant_a <> participant_b)
);

alter table public.ours_direct_chat_wallpapers enable row level security;

drop policy if exists "participants can read shared wallpaper" on public.ours_direct_chat_wallpapers;
create policy "participants can read shared wallpaper"
on public.ours_direct_chat_wallpapers for select to authenticated
using (auth.uid() = participant_a or auth.uid() = participant_b);

drop policy if exists "participants can insert shared wallpaper" on public.ours_direct_chat_wallpapers;
create policy "participants can insert shared wallpaper"
on public.ours_direct_chat_wallpapers for insert to authenticated
with check (auth.uid() = participant_a or auth.uid() = participant_b);

drop policy if exists "participants can update shared wallpaper" on public.ours_direct_chat_wallpapers;
create policy "participants can update shared wallpaper"
on public.ours_direct_chat_wallpapers for update to authenticated
using (auth.uid() = participant_a or auth.uid() = participant_b)
with check (auth.uid() = participant_a or auth.uid() = participant_b);

alter table public.ours_direct_chat_wallpapers replica identity full;
do $$ begin
  alter publication supabase_realtime add table public.ours_direct_chat_wallpapers;
exception when duplicate_object then null;
end $$;
