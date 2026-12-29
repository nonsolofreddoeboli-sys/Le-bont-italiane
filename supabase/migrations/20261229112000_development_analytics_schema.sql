create table if not exists public.site_analytics_events (
 id bigint generated always as identity primary key,
 created_at timestamptz not null default now(),
 visitor_id uuid not null,
 session_id uuid not null,
 page_path text not null check (char_length(page_path)<=500),
 referrer_host text check (referrer_host is null or char_length(referrer_host)<=255),
 device_type text not null check (device_type=any(array['mobile','desktop','tablet','other'])),
 browser text not null check (browser=any(array['Chrome','Safari','Firefox','Edge','Samsung Internet','Other']))
);
create index if not exists site_analytics_events_created_at_idx on public.site_analytics_events(created_at desc);
create index if not exists site_analytics_events_path_created_idx on public.site_analytics_events(page_path,created_at desc);
create index if not exists site_analytics_events_visitor_created_idx on public.site_analytics_events(visitor_id,created_at desc);
alter table public.site_analytics_events enable row level security;
drop policy if exists "Public can record page views" on public.site_analytics_events;
create policy "Public can record page views" on public.site_analytics_events for insert to anon
with check (visitor_id is not null and session_id is not null and char_length(page_path)>=1 and char_length(page_path)<=500);
drop policy if exists "Development admins can read analytics" on public.site_analytics_events;
create policy "Development admins can read analytics" on public.site_analytics_events for select to authenticated
using (coalesce(auth.jwt()->'app_metadata'->>'lbi_admin','false')='true');
