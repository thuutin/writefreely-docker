#!/bin/sh
set -eu

cd /data
config=/data/config.ini
db=/data/writefreely.db

if [ ! -e "$config" ] && [ ! -e "$db" ] && [ -z "$(find /data -mindepth 1 -maxdepth 1 -print -quit)" ]; then
  : "${WRITEFREELY_ADMIN_USER:?Set WRITEFREELY_ADMIN_USER for first start}"
  : "${WRITEFREELY_ADMIN_PASSWORD:?Set WRITEFREELY_ADMIN_PASSWORD for first start}"
  cat > "$config" <<EOF
[server]
bind = ${WRITEFREELY_BIND_HOST:-0.0.0.0}
port = ${WRITEFREELY_BIND_PORT:-8080}
templates_parent_dir = /usr/share/writefreely
static_parent_dir = /usr/share/writefreely
pages_parent_dir = /usr/share/writefreely
keys_parent_dir = /data/keys

[database]
type = sqlite3
filename = /data/writefreely.db

[app]
host = ${WRITEFREELY_HOST:-http://localhost:8080}
site_name = ${WRITEFREELY_SITE_NAME:-WriteFreely}
site_description = ${WRITEFREELY_SITE_DESCRIPTION:-A place to write.}
single_user = ${WRITEFREELY_SINGLE_USER:-true}
open_registration = ${WRITEFREELY_OPEN_REGISTRATION:-false}
federation = ${WRITEFREELY_FEDERATION:-true}
public_stats = ${WRITEFREELY_PUBLIC_STATS:-true}
local_timeline = ${WRITEFREELY_LOCAL_TIMELINE:-false}
user_invites = ${WRITEFREELY_USER_INVITES:-}
EOF
  /usr/local/bin/writefreely keys generate
  /usr/local/bin/writefreely --init-db
  /usr/local/bin/writefreely user create --admin "${WRITEFREELY_ADMIN_USER}:${WRITEFREELY_ADMIN_PASSWORD}"
elif [ ! -f "$config" ] || [ ! -f "$db" ]; then
  echo "WriteFreely data is incomplete or uses a legacy layout: expected both /data/config.ini and /data/writefreely.db. Restore a backup or repair /data; refusing to initialize over existing data." >&2
  exit 1
fi

exec /usr/local/bin/writefreely "$@"
