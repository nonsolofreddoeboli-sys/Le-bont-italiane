-- Prompt 1: fix publication RPC without widening INSERT access.
create or replace function public.publish_catalog_draft(p_id uuid)
returns bigint
language plpgsql
set search_path to 'pg_catalog', 'public'
as $function$
declare
  d public.site_content_drafts%rowtype;
  v bigint;
begin
  if auth.uid() is null or coalesce((select auth.jwt()->'app_metadata'->>'lbi_admin'),'false') <> 'true' then
    raise exception 'admin_required' using errcode='42501';
  end if;
  select * into d
  from public.site_content_drafts
  where id=p_id and owner_id=auth.uid() and status in ('draft','scheduled')
  for update;
  if not found then raise exception 'draft_not_found'; end if;
  if d.status='scheduled' and d.scheduled_for>now() then
    raise exception 'draft_scheduled_for_future';
  end if;
  insert into public.site_content_versions(draft_id,published_by,version_label,content)
  values(d.id,auth.uid(),'Pubblicazione '||to_char(now(),'YYYY-MM-DD HH24:MI'),d.content)
  returning id into v;
  perform set_config('lbi.publish_context','true',true);
  update public.site_content
  set categories=d.content->'categories',
      products=d.content->'products',
      settings=d.content->'settings',
      updated_at=now()
  where id=true;
  if not found then raise exception 'published_catalog_missing'; end if;
  update public.site_content_drafts
  set status='published',updated_at=now()
  where id=d.id;
  return v;
end;
$function$;

create or replace function public.restore_catalog_version(p_version_id bigint)
returns bigint
language plpgsql
set search_path to 'pg_catalog', 'public'
as $function$
declare
  v public.site_content_versions%rowtype;
  new_version bigint;
begin
  if auth.uid() is null or coalesce((select auth.jwt()->'app_metadata'->>'lbi_admin'),'false') <> 'true' then
    raise exception 'admin_required' using errcode='42501';
  end if;
  select * into v from public.site_content_versions where id=p_version_id;
  if not found then raise exception 'version_not_found'; end if;
  insert into public.site_content_versions(draft_id,published_by,version_label,content)
  values(v.draft_id,auth.uid(),'Ripristino versione #'||p_version_id,v.content)
  returning id into new_version;
  perform set_config('lbi.publish_context','true',true);
  update public.site_content
  set categories=v.content->'categories',
      products=v.content->'products',
      settings=v.content->'settings',
      updated_at=now()
  where id=true;
  if not found then raise exception 'published_catalog_missing'; end if;
  return new_version;
end;
$function$;

drop policy if exists "Development admins can read analytics" on public.site_analytics_events;
create policy "Development admins can read analytics" on public.site_analytics_events
for select to authenticated
using (coalesce(((select auth.jwt())->'app_metadata'->>'lbi_admin'),'false')='true');

drop policy if exists "Admins publish only through RPC" on public.site_content;
create policy "Admins publish only through RPC" on public.site_content
for update to authenticated
using (coalesce(((select auth.jwt())->'app_metadata'->>'lbi_admin'),'false')='true'
       and current_setting('lbi.publish_context',true)='true')
with check (coalesce(((select auth.jwt())->'app_metadata'->>'lbi_admin'),'false')='true'
       and current_setting('lbi.publish_context',true)='true');

drop policy if exists "Test admins can manage drafts" on public.site_content_drafts;
create policy "Test admins can manage drafts" on public.site_content_drafts
for all to authenticated
using (coalesce(((select auth.jwt())->'app_metadata'->>'lbi_admin'),'false')='true'
       and owner_id=(select auth.uid()))
with check (coalesce(((select auth.jwt())->'app_metadata'->>'lbi_admin'),'false')='true'
       and owner_id=(select auth.uid()));

drop policy if exists "Test admins can insert versions" on public.site_content_versions;
create policy "Test admins can insert versions" on public.site_content_versions
for insert to authenticated
with check (coalesce(((select auth.jwt())->'app_metadata'->>'lbi_admin'),'false')='true');

drop policy if exists "Test admins can read versions" on public.site_content_versions;
create policy "Test admins can read versions" on public.site_content_versions
for select to authenticated
using (coalesce(((select auth.jwt())->'app_metadata'->>'lbi_admin'),'false')='true');

create index if not exists site_content_versions_draft_id_idx
  on public.site_content_versions(draft_id);
create index if not exists site_content_versions_published_by_idx
  on public.site_content_versions(published_by);
