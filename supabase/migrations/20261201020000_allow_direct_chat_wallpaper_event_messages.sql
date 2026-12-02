-- Permit in-chat system notices for shared wallpaper changes.
alter table public.duo_direct_messages
  drop constraint if exists duo_direct_messages_message_type_check;

alter table public.duo_direct_messages
  add constraint duo_direct_messages_message_type_check
  check (message_type = any (array[
    'text','image','file','audio','video','sticker','view_once','view_twice','wallpaper_event'
  ]::text[]);