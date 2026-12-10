-- Keep the direct-chat bucket aligned with the 100 MiB client upload limit.
-- Video uploads otherwise fail at Storage even though the chat picker accepts them.
update storage.buckets
set file_size_limit = 104857600,
    allowed_mime_types = array(
      select distinct mime
      from unnest(
        coalesce(allowed_mime_types, array[]::text[])
        || array[
          'video/mp4',
          'video/x-m4v',
          'video/quicktime',
          'video/webm'
        ]::text[]
      ) as mime
    )
where id = 'ours-direct-media';
