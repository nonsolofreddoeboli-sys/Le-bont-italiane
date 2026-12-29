#!/usr/bin/env bash
set -euo pipefail

: "\${DATABASE_URL:?Set DATABASE_URL to the source project's PostgreSQL connection string}"
: "\${SUPABASE_URL:?Set SUPABASE_URL to the source project's HTTPS URL}"
: "\${BACKUP_DIR:?Set BACKUP_DIR to a private, preferably encrypted local folder}"

command -v pg_dump >/dev/null
command -v psql >/dev/null
command -v curl >/dev/null
command -v python3 >/dev/null

case "$SUPABASE_URL" in https://*) ;; *) echo "SUPABASE_URL must use HTTPS" >&2; exit 1;; esac
mkdir -p "$BACKUP_DIR/storage/catalog-assets"

pg_dump --format=custom --no-owner --no-acl --schema=public --schema=storage \
  --file="$BACKUP_DIR/database-public-storage.dump" "$DATABASE_URL"

psql "$DATABASE_URL" -X -A -t -v ON_ERROR_STOP=1 \
  -c "select name from storage.objects where bucket_id='catalog-assets' order by name" \
  > "$BACKUP_DIR/catalog-assets-objects.txt"

while IFS= read -r object; do
  [ -n "$object" ] || continue
  encoded="$(python3 -c 'import sys,urllib.parse; print(urllib.parse.quote(sys.argv[1], safe="/"))' "$object")"
  destination="$BACKUP_DIR/storage/catalog-assets/$object"
  mkdir -p "$(dirname "$destination")"
  curl --fail --silent --show-error \
    "$SUPABASE_URL/storage/v1/object/public/catalog-assets/$encoded" \
    --output "$destination"
done < "$BACKUP_DIR/catalog-assets-objects.txt"

(
  cd "$BACKUP_DIR"
  find database-public-storage.dump catalog-assets-objects.txt storage/catalog-assets -type f -print0 \
    | sort -z | xargs -0 sha256sum > SHA256SUMS
)
echo "Backup files written to: $BACKUP_DIR"
echo "Verify SHA256SUMS and test pg_restore into an EMPTY development project before calling this restorable."
