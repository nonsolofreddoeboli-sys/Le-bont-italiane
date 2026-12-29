-- Private archive for original product photographs in the isolated development project.
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('catalog-originals','catalog-originals',false,52428800,array['image/jpeg','image/png','image/webp'])
on conflict(id) do update set public=false,file_size_limit=52428800,allowed_mime_types=excluded.allowed_mime_types;

drop policy if exists "Dev catalog originals admin read" on storage.objects;
create policy "Dev catalog originals admin read" on storage.objects for select to authenticated
using(bucket_id='catalog-originals' and coalesce(((select auth.jwt())->'app_metadata'->>'lbi_admin'),'false')='true');
drop policy if exists "Dev catalog originals admin upload" on storage.objects;
create policy "Dev catalog originals admin upload" on storage.objects for insert to authenticated
with check(bucket_id='catalog-originals' and coalesce(((select auth.jwt())->'app_metadata'->>'lbi_admin'),'false')='true');
drop policy if exists "Dev catalog originals admin update" on storage.objects;
create policy "Dev catalog originals admin update" on storage.objects for update to authenticated
using(bucket_id='catalog-originals' and coalesce(((select auth.jwt())->'app_metadata'->>'lbi_admin'),'false')='true')
with check(bucket_id='catalog-originals' and coalesce(((select auth.jwt())->'app_metadata'->>'lbi_admin'),'false')='true');
drop policy if exists "Dev catalog originals admin delete" on storage.objects;
create policy "Dev catalog originals admin delete" on storage.objects for delete to authenticated
using(bucket_id='catalog-originals' and coalesce(((select auth.jwt())->'app_metadata'->>'lbi_admin'),'false')='true');
