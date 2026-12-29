drop policy if exists "Admins publish only through RPC" on public.site_content;
create policy "Admins publish only through RPC" on public.site_content
for update to authenticated
using (
  coalesce(((select auth.jwt())->'app_metadata'->>'lbi_admin'),'false')='true'
  and (select current_setting('lbi.publish_context',true))='true'
)
with check (
  coalesce(((select auth.jwt())->'app_metadata'->>'lbi_admin'),'false')='true'
  and (select current_setting('lbi.publish_context',true))='true'
);
