# Ambiente di sviluppo

- Progetto Supabase: `lebontaitaliane-development` (`hpgylrtipcsjddtotene`).
- Il build accetta esclusivamente `https://hpgylrtipcsjddtotene.supabase.co` e una chiave `sb_publishable_*`.
- Se le variabili mancano o puntano altrove, il build si interrompe.
- Le variabili Vercel devono essere limitate a Preview e al ramo `develop/phase-1-admin`.
- Nessun riferimento alle credenziali Supabase di produzione deve essere aggiunto al ramo.

## Account amministrativo di test

1. Aprire [Supabase Auth Users](https://supabase.com/dashboard/project/hpgylrtipcsjddtotene/auth/users).
2. Creare un utente di test con email dedicata e password impostata direttamente nella dashboard.
3. Copiare l'UUID dell'utente appena creato.
4. Nel SQL Editor dello stesso progetto di sviluppo eseguire, sostituendo l'UUID:
   ```sql
   update auth.users
   set raw_app_meta_data = coalesce(raw_app_meta_data, '{}'::jsonb)
     || jsonb_build_object('lbi_admin', true)
   where id = 'UUID-UTENTE-DI-TEST';
   ```
5. Disconnettersi e accedere di nuovo per ricevere il claim aggiornato.

Non creare l'utente nel progetto di produzione. Non riutilizzare le password degli account reali.

## Bozze e pubblicazione

- Le modifiche del gestionale vengono inviate a `public.site_content_drafts`.
- La tabella pubblica `public.site_content` viene aggiornata soltanto da `publish_catalog_draft`.
- Le versioni vengono registrate in `public.site_content_versions`.
- RLS richiede il claim `app_metadata.lbi_admin=true` e limita le bozze al proprietario.
- La pubblicazione programmata richiede un worker/cron. Non è stato attivato alcun servizio a pagamento; la schedulazione automatica resta da implementare.

## Backup

Il catalogo logico di sviluppo è stato copiato senza password, sessioni o email amministrative. Le URL delle immagini che puntavano allo Storage di produzione sono state rimosse dalla copia. I file originali non sono stati scaricati né duplicati: questo non è un backup integrale.

Per un backup ripristinabile completo, esportare da Supabase con `pg_dump` schema+dati e scaricare il bucket `catalog-assets` con un client Storage autorizzato; conservare entrambi in un archivio privato cifrato. Verificare il ripristino in un progetto temporaneo prima di dichiarare il backup valido.
