#!/usr/bin/env bash
# =============================================================================
# PROJECT 08: CINEMA & MOVIE ROOM MANAGEMENT SYSTEM
# File: list_backups.sh
# Description: Discovery script to list all available database backups.
#
# Usage:
#   chmod +x list_backups.sh
#   ./list_backups.sh
# =============================================================================

BACKUP_DIR="$(dirname "$0")/backups"

echo "============================================================================="
echo "CINEMA DATABASE BACKUP DISCOVERY"
echo "============================================================================="
echo "Backup Directory: $BACKUP_DIR"
echo "-----------------------------------------------------------------------------"

if [[ ! -d "$BACKUP_DIR" ]]; then
    echo "ERROR: Backup directory does not exist."
    exit 1
fi

# List files with details
# Format: Name | Size | Date
printf "%-35s | %-10s | %-20s\n" "Backup Filename" "Size" "Created At"
printf "%s\n" "-----------------------------------------------------------------------------"

find "$BACKUP_DIR" -name "cinema_db_*.sql.gz" -type f | sort -r | while read -r file; do
    name=$(basename "$file")
    size=$(du -sh "$file" | cut -f1)
    # Get creation date from filename (YYYYMMDD_HHMMSS)
    ts=$(echo "$name" | grep -oE "[0-9]{8}_[0-9]{6}")
    if [[ -n "$ts" ]]; then
        date_str=$(date -d "${ts:0:8} ${ts:9:2}:${ts:11:2}:${ts:13:2}" "+%Y-%m-%d %H:%M:%S" 2>/dev/null || echo "Unknown")
    else
        date_str=$(date -r "$file" "+%Y-%m-%d %H:%M:%S" 2>/dev/null || echo "Unknown")
    fi
    printf "%-35s | %-10s | %-20s\n" "$name" "$size" "$date_str"
done

echo "-----------------------------------------------------------------------------"
latest=$(readlink -f "$BACKUP_DIR/cinema_db_latest.sql.gz" 2>/dev/null || ls -t "$BACKUP_DIR"/cinema_db_*.sql.gz 2>/dev/null | head -n1)
if [[ -n "$latest" ]]; then
    echo "Latest Backup: $(basename "$latest")"
else
    echo "No backups found."
fi
echo "============================================================================="
