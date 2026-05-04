#!/usr/bin/env bash
# =============================================================================
# PROJECT 08: CINEMA & MOVIE ROOM MANAGEMENT SYSTEM
# File: backup.sh
# Description: Automated backup script using mysqldump.
#              Produces a timestamped, compressed .sql.gz file.
#              Safe for use on a live database (--single-transaction).
#
# Usage:
#   chmod +x backup.sh
#   ./backup.sh                        # manual run
#   ./backup.sh --dry-run              # print what would happen, no files written
#
# Cron schedule examples (see bottom of file):
#   Daily at 02:00   →  0 2 * * *  /path/to/backup.sh
#   Every 6 hours    →  0 */6 * * * /path/to/backup.sh
# =============================================================================

set -euo pipefail          # exit on error, unset variable, or pipe failure

# ─── Configuration ────────────────────────────────────────────────────────────
DB_HOST="${DB_HOST:-localhost}"
DB_PORT="${DB_PORT:-3306}"
DB_NAME="${DB_NAME:-cinema_db}"
DB_USER="${DB_USER:-cinema_admin}"
DB_PASSWORD="${DB_PASSWORD:-Admin@Cinema2025!}"

BACKUP_DIR="${BACKUP_DIR:-$(dirname "$0")/backups}"
RETENTION_DAYS="${RETENTION_DAYS:-30}"     # delete backups older than this
LOG_FILE="${BACKUP_DIR}/backup.log"

# ─── Dry-run flag ─────────────────────────────────────────────────────────────
DRY_RUN=false
if [[ "${1:-}" == "--dry-run" ]]; then
    DRY_RUN=true
    echo "[DRY-RUN] No files will be written."
fi

# ─── Helpers ──────────────────────────────────────────────────────────────────
TIMESTAMP=$(date '+%Y%m%d_%H%M%S')
BACKUP_FILE="${BACKUP_DIR}/cinema_db_${TIMESTAMP}.sql.gz"
LATEST_LINK="${BACKUP_DIR}/cinema_db_latest.sql.gz"

log() {
    local msg="[$(date '+%Y-%m-%d %H:%M:%S')] $*"
    echo "$msg"
    if [[ "$DRY_RUN" == false ]]; then
        echo "$msg" >> "$LOG_FILE"
    fi
}

# ─── Pre-flight checks ────────────────────────────────────────────────────────
if ! command -v mysqldump &>/dev/null; then
    log "ERROR: mysqldump not found. Install mysql-client and try again."
    exit 1
fi

if ! command -v gzip &>/dev/null; then
    log "ERROR: gzip not found. Install gzip and try again."
    exit 1
fi

# ─── Create backup directory ──────────────────────────────────────────────────
if [[ "$DRY_RUN" == false ]]; then
    mkdir -p "$BACKUP_DIR"
fi
log "Backup directory : $BACKUP_DIR"
log "Target file      : $BACKUP_FILE"
log "Database         : $DB_NAME @ $DB_HOST:$DB_PORT"

# ─── Run mysqldump ────────────────────────────────────────────────────────────
#
# Key flags explained:
#   --single-transaction   — consistent snapshot without locking tables
#                            (uses a repeatable-read transaction for InnoDB)
#   --routines             — includes stored procedures and UDFs
#   --triggers             — includes all triggers
#   --events               — includes scheduled events (future-proofing)
#   --set-gtid-purged=OFF  — avoids GTID errors when restoring to replicas
#   --column-statistics=0  — suppresses errors on older MySQL versions
#
log "Starting mysqldump..."

DUMP_CMD=(
    mysqldump
    --host="$DB_HOST"
    --port="$DB_PORT"
    --user="$DB_USER"
    --password="$DB_PASSWORD"
    --single-transaction
    --routines
    --triggers
    --events
    --set-gtid-purged=OFF
    --column-statistics=0
    --databases "$DB_NAME"
)

if [[ "$DRY_RUN" == true ]]; then
    log "[DRY-RUN] Would run: ${DUMP_CMD[*]} | gzip > $BACKUP_FILE"
else
    if "${DUMP_CMD[@]}" 2>/tmp/mysqldump_stderr | gzip > "$BACKUP_FILE"; then
        STDERR_OUT=$(cat /tmp/mysqldump_stderr)
        # mysqldump exits 0 even on password warnings — filter them out
        if echo "$STDERR_OUT" | grep -qi "error"; then
            log "WARNING: mysqldump reported errors:"
            log "$STDERR_OUT"
        fi
        log "Dump complete."
    else
        log "ERROR: mysqldump failed. Check credentials and MySQL connectivity."
        cat /tmp/mysqldump_stderr >&2
        exit 1
    fi
fi

# ─── Update 'latest' symlink ──────────────────────────────────────────────────
if [[ "$DRY_RUN" == false ]]; then
    # On Windows/Git Bash, ln -s might fail. Fallback to cp if it does.
    if ln -sf "$BACKUP_FILE" "$LATEST_LINK" 2>/dev/null; then
        log "Latest symlink updated → $LATEST_LINK"
    else
        cp "$BACKUP_FILE" "$LATEST_LINK"
        log "Latest backup copied (symlink failed) → $LATEST_LINK"
    fi

    # File size feedback
    SIZE=$(du -sh "$BACKUP_FILE" | cut -f1)
    log "Backup size      : $SIZE"
fi

# ─── Rotate old backups ───────────────────────────────────────────────────────
if [[ "$DRY_RUN" == false ]]; then
    log "Removing backups older than ${RETENTION_DAYS} days..."
    DELETED=$(find "$BACKUP_DIR" \
        -maxdepth 1 \
        -name "cinema_db_*.sql.gz" \
        -mtime +"$RETENTION_DAYS" \
        -print -delete | wc -l)
    log "Deleted $DELETED old backup(s)."
else
    log "[DRY-RUN] Would rotate files older than ${RETENTION_DAYS} days."
fi

log "Backup finished successfully."

# =============================================================================
# HOW TO RESTORE
# =============================================================================
#
# 1. Decompress and pipe into MySQL:
#
#      gunzip -c backups/cinema_db_20250501_020000.sql.gz \
#        | mysql -u cinema_admin -p
#
# 2. Or use the 'latest' symlink:
#
#      gunzip -c backups/cinema_db_latest.sql.gz \
#        | mysql -u cinema_admin -p
#
# 3. Restore to a specific database name (override):
#
#      gunzip -c backups/cinema_db_latest.sql.gz \
#        | sed 's/`cinema_db`/`cinema_db_restore`/g' \
#        | mysql -u cinema_admin -p
#
# 4. Verify after restore:
#
#      mysql -u cinema_admin -p cinema_db -e "
#        SELECT 'Movies',     COUNT(*) FROM Movies      UNION ALL
#        SELECT 'Screenings', COUNT(*) FROM Screenings  UNION ALL
#        SELECT 'Tickets',    COUNT(*) FROM Tickets;
#      "
#
# =============================================================================
# CRON SCHEDULE EXAMPLES
# =============================================================================
#
# Edit with:  crontab -e
#
# Daily backup at 02:00 AM:
#   0 2 * * * DB_PASSWORD='Admin@Cinema2025!' /path/to/backup.sh >> /var/log/cinema_backup.log 2>&1
#
# Every 6 hours:
#   0 */6 * * * DB_PASSWORD='Admin@Cinema2025!' /path/to/backup.sh >> /var/log/cinema_backup.log 2>&1
#
# Weekly on Sunday at 03:00 AM (keep 4 weeks):
#   0 3 * * 0 RETENTION_DAYS=28 DB_PASSWORD='Admin@Cinema2025!' /path/to/backup.sh
#
# Note: Store the password in /etc/environment or a secrets manager
#       rather than inline in crontab for production use.
#
# =============================================================================