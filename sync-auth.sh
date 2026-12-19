#!/bin/sh
set -e

AUTH_DIR="/data/auth"
GIST_FILE="aistudio2api-auth.tar.gz.b64"
mkdir -p "$AUTH_DIR"

restore_auth() {
  if [ -z "$GIST_TOKEN" ] || [ -z "$GIST_ID" ]; then
    echo "[sync] GIST_TOKEN or GIST_ID not set; skipping restore."
    return 0
  fi
  echo "[sync] Restoring /data/auth from private GitHub Gist..."
  CONTENT=$(curl -sf -H "Authorization: Bearer $GIST_TOKEN" \
    "https://api.github.com/gists/$GIST_ID" \
    | node -e "const d = JSON.parse(require('fs').readFileSync(0,'utf8')); console.log((d.files && d.files['$GIST_FILE'] && d.files['$GIST_FILE'].content) || '');" 2>/dev/null || true)

  if [ -n "$CONTENT" ] && [ "$CONTENT" != "init" ]; then
    echo "$CONTENT" | base64 -d | tar -xz -C /data && echo "[sync] Restore complete." || echo "[sync] Could not extract backup (starting fresh)."
  else
    echo "[sync] No backup found in Gist yet (starting fresh)."
  fi
}

backup_auth() {
  if [ -z "$GIST_TOKEN" ] || [ -z "$GIST_ID" ]; then
    return 0
  fi
  if [ -z "$(ls -A "$AUTH_DIR" 2>/dev/null)" ]; then
    return 0
  fi
  B64=$(tar -cz -C /data auth | base64 -w 0)
  HASH=$(printf '%s' "$B64" | sha256sum | awk '{print $1}')
  if [ "$HASH" = "$LAST_HASH" ]; then
    return 0
  fi
  LAST_HASH="$HASH"
  PAYLOAD=$(printf '{"files":{"%s":{"content":"%s"}}}' "$GIST_FILE" "$B64")
  curl -sf -X PATCH \
    -H "Authorization: Bearer $GIST_TOKEN" \
    -H "Content-Type: application/json" \
    -d "$PAYLOAD" \
    "https://api.github.com/gists/$GIST_ID" > /dev/null \
    && echo "[sync] Backed up /data/auth to Gist." \
    || echo "[sync] Backup failed (will retry)."
}

# 1. Restore before starting AIStudio2API
restore_auth

# 2. Check for changes every 2 minutes in the background
LAST_HASH=""
(
  while true; do
    sleep 120
    backup_auth
  done
) &

# 3. Also back up on graceful shutdown
trap 'backup_auth; exit 0' TERM INT

# 4. Run the original command
exec aistudio2api -open-ui=false
