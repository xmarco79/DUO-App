-- Restore the public RPC used by the client when opening temporary media.
-- The implementation already enforces conversation membership and view limits.
create or replace function public.consume_ours_temporary_media(p_message_id uuid)
returns text
language sql
security invoker
set search_path = pg_catalog, public, private
as $$
  select private.consume_ours_temporary_media_impl(p_message_id);
$$;
alter function public.consume_ours_temporary_media(uuid) owner to postgres;
revoke all on function public.consume_ours_temporary_media(uuid) from public, anon;
grant execute on function public.consume_ours_temporary_media(uuid) to authenticated;

-- The client has supported two-view media since its UI was added; the original
-- message-type constraint only allowed view_once and rejected view_twice rows.
alter table public.duo_direct_messages
  drop constraint if exists duo_direct_messages_message_type_check;
alter table public.duo_direct_messages
  add constraint duo_direct_messages_message_type_check
  check (message_type = any (array[
    'text','image','file','audio','video','sticker','view_once','view_twice'
  ]::text[]));
