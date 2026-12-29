# Migrazioni Supabase

Nel progetto originale risultano registrate queste sei migrazioni:

- `20261031140234_create_secure_online_catalog`
- `20261031140640_lock_trigger_search_path`
- `20261031141421_allow_two_catalog_admin_emails`
- `20261031141829_authorize_two_admins_for_catalog_images`
- `20261107142705_repair_catalog_admin_rls`
- `20261107143017_allow_admin_select_catalog_assets_for_upsert`

Il connettore ha restituito versioni e nomi, ma non i corpi SQL originali. Per questo il progetto development è stato ricostruito tramite introspezione dello schema live (tabelle, colonne, funzione trigger e policy RLS), non dichiarando una replay byte-per-byte delle sei migrazioni. Le migrazioni applicate per la fase 1 sono registrate nel progetto development e le relative modifiche sono descritte in `supabase/DEVELOPMENT.md`.

Non inserire dump del catalogo, credenziali o dati personali in questo repository: il repository GitHub è pubblico.
