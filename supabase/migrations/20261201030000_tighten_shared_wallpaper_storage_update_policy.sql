drop policy if exists "shared wallpaper participants update" on storage.objects;
create policy "shared wallpaper participants update" on storage.objects for update to authenticated
using (bucket_id='ours-direct-media' and exists (
 select 1 from public.ours_direct_chat_wallpapers w where w.wallpaper_path=name and (auth.uid()=w.participant_a or auth.uid()=w.participant_b)
)) with check (bucket_id='ours-direct-media' and (storage.foldername(name))[2]=auth.uid()::text);