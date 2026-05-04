#!/usr/bin/env bash
# =============================================================================
# PROJECT 08: CINEMA & MOVIE ROOM MANAGEMENT SYSTEM
# File: restore.sh
# Description: Automated database restoration script.
#              Restores from a .sql.gz backup file.
#
# Usage:
#   chmod +x restore.sh
#   ./restore.sh                       # restores from 'latest' backup
#   ./restore.sh <path_to_file.sql.gz> # restores from specific file
# =============================================================================

set -euo pipefail

# ─── Configuration ────────────────────────────────────────────────────────────
DB_HOST="${DB_HOST:-localhost}"
DB_PORT="${DB_PORT:-3306}"
DB_NAME="${DB_NAME:-cinema_db}"
DB_USER="${DB_USER:-cinema_admin}"
DB_PASSWORD="${DB_PASSWORD:-Admin@Cinema2025!}"

BACKUP_DIR="$(dirname "$0")/backups"
DEFAULT_BACKUP="${BACKUP_DIR}/cinema_db_latest.sql.gz"

# ─── Determine target file ───────────────────────────────────────────────────
RESTORE_FILE="${1:-$DEFAULT_BACKUP}"

# ─── Helpers ──────────────────────────────────────────────────────────────────
log() {
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] $*"
}

# ─── Pre-flight checks ────────────────────────────────────────────────────────
if ! command -v mysql &>/dev/null; then
    log "ERROR: mysql client not found."
    exit 1
fi

if ! command -v gunzip &>/dev/null; then
    log "ERROR: gunzip not found."
    exit 1
fi

if [[ ! -f "$RESTORE_FILE" ]]; then
    log "ERROR: Backup file not found: $RESTORE_FILE"
    exit 1
fi

# ─── Confirm Restoration ──────────────────────────────────────────────────────
log "WARNING: This will overwrite the database '$DB_NAME' at $DB_HOST:$DB_PORT"
read -p "Are you sure you want to proceed? (y/N) " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    log "Restoration cancelled."
    exit 0
fi

# ─── Run Restoration ──────────────────────────────────────────────────────────
log "Restoring from $RESTORE_FILE..."

# We use gunzip -c to pipe the decompressed SQL directly into mysql
if gunzip -c "$RESTORE_FILE" | mysql --host="$DB_HOST" --port="$DB_PORT" --user="$DB_USER" --password="$DB_PASSWORD" 2>/tmp/mysql_restore_stderr; then
    log "Restoration complete."
else
    log "ERROR: Restoration failed."
    cat /tmp/mysql_restore_stderr >&2
    exit 1
fi

# ─── Verification ─────────────────────────────────────────────────────────────
log "Verifying data..."
mysql --host="$DB_HOST" --port="$DB_PORT" --user="$DB_USER" --password="$DB_PASSWORD" "$DB_NAME" -e "
    SELECT 'Movies' AS TableName, COUNT(*) AS RowCount FROM Movies
    UNION ALL
    SELECT 'Screenings', COUNT(*) FROM Screenings
    UNION ALL
    SELECT 'Tickets', COUNT(*) FROM Tickets;
"

log "Restoration finished successfully."
