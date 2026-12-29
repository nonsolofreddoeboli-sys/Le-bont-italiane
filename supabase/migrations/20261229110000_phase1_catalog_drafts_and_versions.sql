create table if not exists public.site_content (
 id boolean primary key default true check (id = true),
 categories jsonb not null default '[]'::jsonb,
 products jsonb not null default '{}'::jsonb,
 settings jsonb not null default '{}'::jsonb,
 updated_at timestamptz not null default now()
);
create or replace function public.set_site_content_updated_at()
returns trigger language plpgsql set search_path = pg_catalog
as $$ begin new.updated_at = now(); return new; end; $$;
drop trigger if exists set_site_content_updated_at on public.site_content;
create trigger set_site_content_updated_at before update on public.site_content
for each row execute function public.set_site_content_updated_at();

create table if not exists public.site_content_drafts (
 id uuid primary key default gen_random_uuid(),
 owner_id uuid not null references auth.users(id) on delete cascade,
 title text not null default 'Bozza',
 content jsonb not null,
 status text not null default 'draft' check (status in ('draft','scheduled','published','archived')),
 scheduled_for timestamptz,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 constraint scheduled_draft_has_time check (status <> 'scheduled' or scheduled_for is not null)
);
create index if not exists site_content_drafts_owner_updated_idx on public.site_content_drafts(owner_id,updated_at desc);
create index if not exists site_content_drafts_scheduled_idx on public.site_content_drafts(scheduled_for) where status='scheduled';
create table if not exists public.site_content_versions (
 id bigint generated always as identity primary key,
 draft_id uuid references public.site_content_drafts(id) on delete set null,
 published_by uuid references auth.users(id) on delete set null,
 version_label text not null,
 content jsonb not null,
 created_at timestamptz not null default now()
);
create index if not exists site_content_versions_created_idx on public.site_content_versions(created_at desc);

alter table public.site_content enable row level security;
alter table public.site_content_drafts enable row level security;
alter table public.site_content_versions enable row level security;
drop policy if exists "Public can read published catalog" on public.site_content;
create policy "Public can read published catalog" on public.site_content for select to anon,authenticated using (true);
drop policy if exists "Test admins can manage drafts" on public.site_content_drafts;
create policy "Test admins can manage drafts" on public.site_content_drafts for all to authenticated
using (coalesce(auth.jwt()->'app_metadata'->>'lbi_admin','false')='true' and owner_id=auth.uid())
with check (coalesce(auth.jwt()->'app_metadata'->>'lbi_admin','false')='true' and owner_id=auth.uid());
drop policy if exists "Test admins can read versions" on public.site_content_versions;
create policy "Test admins can read versions" on public.site_content_versions for select to authenticated
using (coalesce(auth.jwt()->'app_metadata'->>'lbi_admin','false')='true');
drop policy if exists "Test admins can insert versions" on public.site_content_versions;
create policy "Test admins can insert versions" on public.site_content_versions for insert to authenticated
with check (coalesce(auth.jwt()->'app_metadata'->>'lbi_admin','false')='true');

drop policy if exists "Admins publish only through RPC" on public.site_content;
create policy "Admins publish only through RPC" on public.site_content for update to authenticated
using (coalesce(auth.jwt()->'app_metadata'->>'lbi_admin','false')='true' and current_setting('lbi.publish_context',true)='true')
with check (coalesce(auth.jwt()->'app_metadata'->>'lbi_admin','false')='true' and current_setting('lbi.publish_context',true)='true');

create or replace function public.save_catalog_draft(p_id uuid,p_title text,p_content jsonb)
returns uuid language plpgsql security invoker set search_path=pg_catalog,public as $$
declare v_id uuid;
begin
 if auth.uid() is null or coalesce(auth.jwt()->'app_metadata'->>'lbi_admin','false') <> 'true' then raise exception 'admin_required' using errcode='42501'; end if;
 if jsonb_typeof(p_content)<>'object' or not (p_content ? 'categories' and p_content ? 'products' and p_content ? 'settings') then raise exception 'invalid_catalog_payload'; end if;
 if p_id is null then
  insert into public.site_content_drafts(owner_id,title,content) values(auth.uid(),coalesce(nullif(p_title,''),'Bozza'),p_content) returning id into v_id;
 else
  update public.site_content_drafts set title=coalesce(nullif(p_title,''),'Bozza'),content=p_content,updated_at=now() where id=p_id and owner_id=auth.uid() and status='draft' returning id into v_id;
  if v_id is null then raise exception 'draft_not_found_or_not_editable'; end if;
 end if;
 return v_id;
end; $$;

create or replace function public.publish_catalog_draft(p_id uuid)
returns bigint language plpgsql security invoker set search_path=pg_catalog,public as $$
declare d public.site_content_drafts%rowtype; v bigint;
begin
 if auth.uid() is null or coalesce(auth.jwt()->'app_metadata'->>'lbi_admin','false') <> 'true' then raise exception 'admin_required' using errcode='42501'; end if;
 select * into d from public.site_content_drafts where id=p_id and owner_id=auth.uid() and status in ('draft','scheduled') for update;
 if not found then raise exception 'draft_not_found'; end if;
 if d.status='scheduled' and d.scheduled_for>now() then raise exception 'draft_scheduled_for_future'; end if;
 insert into public.site_content_versions(draft_id,published_by,version_label,content) values(d.id,auth.uid(),'Pubblicazione '||to_char(now(),'YYYY-MM-DD HH24:MI'),d.content) returning id into v;
 perform set_config('lbi.publish_context','true',true);
 insert into public.site_content(id,categories,products,settings) values(true,d.content->'categories',d.content->'products',d.content->'settings')
 on conflict(id) do update set categories=excluded.categories,products=excluded.products,settings=excluded.settings,updated_at=now();
 update public.site_content_drafts set status='published',updated_at=now() where id=d.id;
 return v;
end; $$;

create or replace function public.restore_catalog_version(p_version_id bigint)
returns bigint language plpgsql security invoker set search_path=pg_catalog,public as $$
declare v public.site_content_versions%rowtype; new_version bigint;
begin
 if auth.uid() is null or coalesce(auth.jwt()->'app_metadata'->>'lbi_admin','false') <> 'true' then raise exception 'admin_required' using errcode='42501'; end if;
 select * into v from public.site_content_versions where id=p_version_id;
 if not found then raise exception 'version_not_found'; end if;
 insert into public.site_content_versions(draft_id,published_by,version_label,content) values(v.draft_id,auth.uid(),'Ripristino versione #'||p_version_id,v.content) returning id into new_version;
 perform set_config('lbi.publish_context','true',true);
 insert into public.site_content(id,categories,products,settings) values(true,v.content->'categories',v.content->'products',v.content->'settings')
 on conflict(id) do update set categories=excluded.categories,products=excluded.products,settings=excluded.settings,updated_at=now();
 return new_version;
end; $$;
revoke all on function public.publish_catalog_draft(uuid) from public,anon;
grant execute on function public.publish_catalog_draft(uuid) to authenticated;
revoke all on function public.restore_catalog_version(bigint) from public,anon;
grant execute on function public.restore_catalog_version(bigint) to authenticated;
revoke all on function public.save_catalog_draft(uuid,text,jsonb) from public,anon;
grant execute on function public.save_catalog_draft(uuid,text,jsonb) to authenticated;
