insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('catalog-assets','catalog-assets',true,10485760,array['image/jpeg','image/png','image/webp'])
on conflict(id) do nothing;
drop policy if exists "Dev catalog assets public read" on storage.objects;
create policy "Dev catalog assets public read" on storage.objects for select to anon,authenticated using(bucket_id='catalog-assets');
drop policy if exists "Dev catalog admins upload" on storage.objects;
create policy "Dev catalog admins upload" on storage.objects for insert to authenticated with check(bucket_id='catalog-assets' and coalesce(auth.jwt()->'app_metadata'->>'lbi_admin','false')='true');
drop policy if exists "Dev catalog admins update" on storage.objects;
create policy "Dev catalog admins update" on storage.objects for update to authenticated using(bucket_id='catalog-assets' and coalesce(auth.jwt()->'app_metadata'->>'lbi_admin','false')='true') with check(bucket_id='catalog-assets' and coalesce(auth.jwt()->'app_metadata'->>'lbi_admin','false')='true');
drop policy if exists "Dev catalog admins delete" on storage.objects;
create policy "Dev catalog admins delete" on storage.objects for delete to authenticated using(bucket_id='catalog-assets' and coalesce(auth.jwt()->'app_metadata'->>'lbi_admin','false')='true');
