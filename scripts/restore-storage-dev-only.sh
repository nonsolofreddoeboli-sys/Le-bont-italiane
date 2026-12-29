#!/usr/bin/env bash
set -euo pipefail

: "\${SUPABASE_URL:?Set SUPABASE_URL to the target development project}"
: "\${SUPABASE_SERVICE_ROLE_KEY:?Set the target project's service_role key locally; never commit or share it}"
: "\${BACKUP_DIR:?Set BACKUP_DIR to the backup folder}"
: "\${CONFIRM_EMPTY_TARGET:?Set CONFIRM_EMPTY_TARGET=YES only for a new/empty development target}"

[ "$CONFIRM_EMPTY_TARGET" = "YES" ] || { echo "Target confirmation missing" >&2; exit 1; }
case "$SUPABASE_URL" in
  https://hpgylrtipcsjddtotene.supabase.co) ;;
  *) echo "Refusing restore: target must be the isolated development project." >&2; exit 1 ;;
esac
command -v curl >/dev/null
command -v python3 >/dev/null
command -v file >/dev/null

while IFS= read -r object; do
  [ -n "$object" ] || continue
  case "$object" in /*|../*|*/../*|*/..) echo "Unsafe object path: $object" >&2; exit 1;; esac
  source="$BACKUP_DIR/storage/catalog-assets/$object"
  [ -f "$source" ] || { echo "Missing backup object: $object" >&2; exit 1; }
  encoded="$(python3 -c 'import sys,urllib.parse; print(urllib.parse.quote(sys.argv[1], safe="/"))' "$object")"
  curl --fail --silent --show-error -X POST \
    -H "Authorization: Bearer $SUPABASE_SERVICE_ROLE_KEY" \
    -H "apikey: $SUPABASE_SERVICE_ROLE_KEY" \
    -H "x-upsert: true" \
    -H "Content-Type: $(file --mime-type -b "$source")" \
    --data-binary "@$source" \
    "$SUPABASE_URL/storage/v1/object/catalog-assets/$encoded" >/dev/null
done < "$BACKUP_DIR/catalog-assets-objects.txt"

echo "Storage objects restored. Database dump restoration must be done separately into an empty development database with pg_restore."
