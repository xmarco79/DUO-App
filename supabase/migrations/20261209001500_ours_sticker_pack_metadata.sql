alter table public.duo_stickers
  add column if not exists author_name text not null default 'OURS',
  add column if not exists pack_cover_path text;

comment on column public.duo_stickers.author_name is
  'Display author for the sticker pack entry.';
comment on column public.duo_stickers.pack_cover_path is
  'Storage path used as the shared sticker pack cover image.';
