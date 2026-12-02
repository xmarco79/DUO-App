-- Keep at most one pinned message per user in each conversation.
delete from public.ours_direct_message_pins older
using public.ours_direct_message_pins newer
where older.conversation_id = newer.conversation_id
  and older.user_id = newer.user_id
  and (older.created_at < newer.created_at
       or (older.created_at = newer.created_at and older.message_id < newer.message_id));

create unique index if not exists ours_direct_message_pins_one_per_user_conversation
  on public.ours_direct_message_pins(conversation_id, user_id);
