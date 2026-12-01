create table if not exists public.ours_direct_message_reactions (
  id uuid primary key default gen_random_uuid(),
  message_id uuid not null references public.duo_direct_messages(id) on delete cascade,
  conversation_id uuid not null references public.duo_conversations(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  emoji text not null check (emoji in ('❤️','😂','😮','😢','🔥','👍')),
  created_at timestamptz not null default now(),
  constraint ours_direct_message_reactions_message_user_key unique (message_id,user_id)
);
create index if not exists ours_direct_message_reactions_conversation_idx
  on public.ours_direct_message_reactions(conversation_id,message_id);
alter table public.ours_direct_message_reactions replica identity full;
do $realtime$ begin
  if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename='ours_direct_message_reactions') then
    alter publication supabase_realtime add table public.ours_direct_message_reactions;
  end if;
end $realtime$;
alter table public.ours_direct_message_reactions enable row level security;
grant select,insert,update,delete on public.ours_direct_message_reactions to authenticated;

create policy "Conversation members can read direct message reactions"
  on public.ours_direct_message_reactions for select to authenticated
  using (exists (
    select 1 from public.duo_conversation_members cm
    where cm.conversation_id=ours_direct_message_reactions.conversation_id
      and cm.user_id=(select auth.uid())
  ));

create policy "Conversation members can add their own direct message reactions"
  on public.ours_direct_message_reactions for insert to authenticated
  with check (
    user_id=(select auth.uid())
    and exists (
      select 1 from public.duo_conversation_members cm
      where cm.conversation_id=ours_direct_message_reactions.conversation_id
        and cm.user_id=(select auth.uid())
    )
    and exists (
      select 1 from public.duo_direct_messages dm
      where dm.id=ours_direct_message_reactions.message_id
        and dm.conversation_id=ours_direct_message_reactions.conversation_id
    )
  );

create policy "Users can change their own direct message reactions"
  on public.ours_direct_message_reactions for update to authenticated
  using (
    user_id=(select auth.uid())
    and exists (
      select 1 from public.duo_conversation_members cm
      where cm.conversation_id=ours_direct_message_reactions.conversation_id
        and cm.user_id=(select auth.uid())
    )
  )
  with check (
    user_id=(select auth.uid())
    and exists (
      select 1 from public.duo_conversation_members cm
      where cm.conversation_id=ours_direct_message_reactions.conversation_id
        and cm.user_id=(select auth.uid())
    )
    and exists (
      select 1 from public.duo_direct_messages dm
      where dm.id=ours_direct_message_reactions.message_id
        and dm.conversation_id=ours_direct_message_reactions.conversation_id
    )
  );

create policy "Users can remove their own direct message reactions"
  on public.ours_direct_message_reactions for delete to authenticated
  using (
    user_id=(select auth.uid())
    and exists (
      select 1 from public.duo_conversation_members cm
      where cm.conversation_id=ours_direct_message_reactions.conversation_id
        and cm.user_id=(select auth.uid())
    )
  );
