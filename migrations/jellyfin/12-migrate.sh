#!/usr/bin/env bash
set -euo pipefail

MIGRATIONS_DIR="${MIGRATIONS_DIR:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
# shellcheck source=SCRIPTDIR/../lib.sh
. "$MIGRATIONS_DIR/lib.sh"

assert_compose_image 'jellyfin/jellyfin:12.'

config="$DATA_ROOT/jellyfin/config"
backup_path "$config" jellyfin-config

info "running the Jellyfin 12 system migration without serving requests"
set +e
migration_output="$(compose_svc run --rm --no-deps jellyfin --mode MigrateSystem 2>&1)"
rc=$?
set -e
printf '%s\n' "$migration_output"

# Jellyfin 12 logs fatal startup and migration errors but exits 0. Only the
# v13 series propagates that failure through the exit code.
if (( rc != 0 )); then
  die "MigrateSystem exited $rc; restore $BACKUP_DIR/jellyfin-config.tar.gz before retrying"
fi
if grep -Eqi 'error while starting server|\[FTL\]|migration failed|failed to migrate|database is locked|database is corrupt' <<< "$migration_output"; then
  die "MigrateSystem reported a fatal migration error; restore $BACKUP_DIR/jellyfin-config.tar.gz before retrying"
fi

info "offline migration finished; the runner restarts Jellyfin on 12.4"
