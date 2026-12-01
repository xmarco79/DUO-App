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

-- Shared wallpaper media is stored in the existing direct-media bucket.
insert into storage.buckets (id,name,public) values ('ours-direct-media','ours-direct-media',false)
on conflict (id) do nothing;

drop policy if exists "shared wallpaper participants read" on storage.objects;
create policy "shared wallpaper participants read" on storage.objects for select to authenticated
using (bucket_id='ours-direct-media' and exists (
 select 1 from public.ours_direct_chat_wallpapers w where w.wallpaper_path=name and (auth.uid()=w.participant_a or auth.uid()=w.participant_b)
));
drop policy if exists "shared wallpaper participants upload" on storage.objects;
create policy "shared wallpaper participants upload" on storage.objects for insert to authenticated
with check (bucket_id='ours-direct-media' and (storage.foldername(name))[2]=auth.uid()::text);
drop policy if exists "shared wallpaper participants update" on storage.objects;
create policy "shared wallpaper participants update" on storage.objects for update to authenticated
using (bucket_id='ours-direct-media' and exists (
 select 1 from public.ours_direct_chat_wallpapers w where w.wallpaper_path=name and (auth.uid()=w.participant_a or auth.uid()=w.participant_b)
)) with check (bucket_id='ours-direct-media');

-- Keep the participant pair stable once a conversation wallpaper row is created.
create or replace function public.ours_prevent_wallpaper_pair_change()
returns trigger language plpgsql as $$
begin
 if new.conversation_id <> old.conversation_id or new.participant_a <> old.participant_a or new.participant_b <> old.participant_b then
  raise exception 'Shared wallpaper participant pair cannot be changed';
 end if;
 return new;
end; $$;
drop trigger if exists ours_wallpaper_pair_immutable on public.ours_direct_chat_wallpapers;
create trigger ours_wallpaper_pair_immutable before update on public.ours_direct_chat_wallpapers
for each row execute function public.ours_prevent_wallpaper_pair_change();
