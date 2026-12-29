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


## Esportazione e ripristino del backup

Il repository è pubblico: non salvare qui dump, fotografie o chiavi.

Per preparare un backup privato locale:
```bash
export DATABASE_URL='postgresql://...'
export SUPABASE_URL='https://<project-ref>.supabase.co'
export BACKUP_DIR='/percorso/su/disco-privato-cifrato/le-bonta-backup'
bash scripts/backup-public-and-storage.sh
```
Lo script esporta gli schemi `public` e `storage` in formato PostgreSQL custom, elenca gli oggetti del bucket `catalog-assets`, scarica i file pubblici e genera `SHA256SUMS`. Non esporta utenti/password/sessioni di Auth. Non eseguire il backup su un disco condiviso o non cifrato.

Per ripristinare il dump database, usare un database development vuoto:
```bash
pg_restore --no-owner --no-acl --dbname="$RESTORE_DATABASE_URL" "$BACKUP_DIR/database-public-storage.dump"
```
Il ripristino Storage è separato e lo script `scripts/restore-storage-dev-only.sh` accetta esclusivamente il project ref di sviluppo. Richiede `SUPABASE_SERVICE_ROLE_KEY` impostata localmente e `CONFIRM_EMPTY_TARGET=YES`; non inserirla mai in Git o in chat.

**Stato attuale:** gli script sono predisposti ma non eseguiti: non sono disponibili la stringa di connessione PostgreSQL e una chiave amministrativa locale per il trasferimento. Finché non si esegue il backup e non si prova il ripristino, il backup integrale resta NON verificato.
