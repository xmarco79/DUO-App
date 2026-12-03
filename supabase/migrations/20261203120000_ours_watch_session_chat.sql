create table if not exists public.ours_watch_messages (
  id uuid primary key default gen_random_uuid(),
  session_id uuid not null references public.ours_watch_sessions(id) on delete cascade,
  space_id uuid not null references public.duo_spaces(id) on delete cascade,
  sender_id uuid not null references auth.users(id) on delete cascade,
  body text not null check (char_length(btrim(body)) between 1 and 2000),
  created_at timestamptz not null default now()
);

create index if not exists ours_watch_messages_session_created_idx
  on public.ours_watch_messages (session_id, created_at);

alter table public.ours_watch_messages enable row level security;

drop policy if exists "watch members can read session chat" on public.ours_watch_messages;
create policy "watch members can read session chat"
  on public.ours_watch_messages for select to authenticated
  using (exists (
    select 1 from public.duo_members m
    where m.space_id = ours_watch_messages.space_id
      and m.user_id = (select auth.uid())
  ));

drop policy if exists "watch members can send session chat" on public.ours_watch_messages;
create policy "watch members can send session chat"
  on public.ours_watch_messages for insert to authenticated
  with check (
    sender_id = (select auth.uid())
    and exists (
      select 1 from public.duo_members m
      where m.space_id = ours_watch_messages.space_id
        and m.user_id = (select auth.uid())
    )
    and exists (
      select 1 from public.ours_watch_sessions s
      where s.id = ours_watch_messages.session_id
        and s.space_id = ours_watch_messages.space_id
    )
  );

do $$
begin
  alter publication supabase_realtime add table public.ours_watch_messages;
exception
  when duplicate_object then null;
  when undefined_object then null;
end $$;
