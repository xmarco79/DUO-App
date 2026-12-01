-- Allow the complete emoji picker to persist reactions, not only the six quick reactions.
alter table public.ours_direct_message_reactions
  drop constraint if exists ours_direct_message_reactions_emoji_check;

alter table public.ours_direct_message_reactions
  add constraint ours_direct_message_reactions_emoji_check
  check (length(trim(emoji)) between 1 and 32);
