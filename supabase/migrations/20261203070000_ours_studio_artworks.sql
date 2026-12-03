create table if not exists public.ours_studio_artworks (
  id uuid primary key,
  space_id uuid not null references public.duo_spaces(id) on delete cascade,
  owner_id uuid not null references auth.users(id) on delete cascade,
  scope text not null check (scope in ('personal','shared')),
  title text not null default 'Untitled artwork' check (char_length(title) between 1 and 48),
  document jsonb not null default '{"version":1,"background":4294638327,"grid":false,"layers":[]}'::jsonb
    check (jsonb_typeof(document) = 'object' and pg_column_size(document) <= 4194304),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create index if not exists ours_studio_artworks_space_scope_updated_idx
  on public.ours_studio_artworks (space_id, scope, updated_at desc);

alter table public.ours_studio_artworks enable row level security;

drop policy if exists "OURS members read studio artworks" on public.ours_studio_artworks;
create policy "OURS members read studio artworks"
on public.ours_studio_artworks for select to authenticated
using (
  exists (
    select 1 from public.duo_members m
    where m.space_id = ours_studio_artworks.space_id
      and m.user_id = (select auth.uid())
  )
  and (scope = 'shared' or owner_id = (select auth.uid()))
);

drop policy if exists "OURS members create studio artworks" on public.ours_studio_artworks;
create policy "OURS members create studio artworks"
on public.ours_studio_artworks for insert to authenticated
with check (
  exists (
    select 1 from public.duo_members m
    where m.space_id = ours_studio_artworks.space_id
      and m.user_id = (select auth.uid())
  )
  and owner_id = (select auth.uid())
  and scope in ('personal','shared')
);

drop policy if exists "OURS members update studio artworks" on public.ours_studio_artworks;
create policy "OURS members update studio artworks"
on public.ours_studio_artworks for update to authenticated
using (
  exists (
    select 1 from public.duo_members m
    where m.space_id = ours_studio_artworks.space_id
      and m.user_id = (select auth.uid())
  )
  and (scope = 'shared' or owner_id = (select auth.uid()))
)
with check (
  exists (
    select 1 from public.duo_members m
    where m.space_id = ours_studio_artworks.space_id
      and m.user_id = (select auth.uid())
  )
  and scope in ('personal','shared')
);

drop policy if exists "OURS members delete studio artworks" on public.ours_studio_artworks;
create policy "OURS members delete studio artworks"
on public.ours_studio_artworks for delete to authenticated
using (
  exists (
    select 1 from public.duo_members m
    where m.space_id = ours_studio_artworks.space_id
      and m.user_id = (select auth.uid())
  )
  and (scope = 'shared' or owner_id = (select auth.uid()))
);

grant select, insert, update, delete on public.ours_studio_artworks to authenticated;

do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'ours_studio_artworks'
  ) then
    alter publication supabase_realtime add table public.ours_studio_artworks;
  end if;
end $$;
