#!/bin/zsh
# ============================================
# Qubo Pro Dashcam — WiFi Backup Tool
# ============================================
# Run while connected to Qubo WiFi.
# Downloads only new files each time (skips already-downloaded ones).
# Saves to ~/qubo-backup/recordings/
#
# Usage:
#   ./3_backup.sh               — backup Recordings only
#   ./3_backup.sh --all         — backup Recordings + Images + Timelapse
#   ./3_backup.sh --emergency   — backup Emergency folder only
# ============================================

CAMERA_IP="192.168.1.1"
BASE_URL="http://$CAMERA_IP:8080"
DEVICE_PATH="HERO_IOT/BC_FD_0C_66_27_5A"
BACKUP_ROOT="$HOME/qubo-backup/recordings"
LOG_FILE="$HOME/qubo-backup/backup.log"

# Parse flags
DOWNLOAD_ALL=false
EMERGENCY_ONLY=false
for arg in "$@"; do
  [[ "$arg" == "--all" ]] && DOWNLOAD_ALL=true
  [[ "$arg" == "--emergency" ]] && EMERGENCY_ONLY=true
done

# Decide which folders to back up
if $EMERGENCY_ONLY; then
  SOURCE_FOLDERS=("Recordings/Emergency00")
elif $DOWNLOAD_ALL; then
  SOURCE_FOLDERS=("Recordings" "Images" "Timelapse")
else
  SOURCE_FOLDERS=("Recordings")
fi

mkdir -p "$BACKUP_ROOT"

log() {
  local msg="[$(date '+%Y-%m-%d %H:%M:%S')] $1"
  echo "$msg"
  echo "$msg" >> "$LOG_FILE"
}

# ── Check camera is reachable ─────────────────────────────────────────────────
log "Starting Qubo backup"
log "Camera: $BASE_URL"

if ! nc -z -w 3 "$CAMERA_IP" 8080 2>/dev/null; then
  echo ""
  echo "❌ Cannot reach camera at $CAMERA_IP:8080"
  echo "   Make sure you are connected to Qubo WiFi and the dashcam is powered on."
  exit 1
fi
echo "✅ Camera reachable"
echo ""

# ── HTML parser: extract file/folder hrefs from a directory listing ───────────
parse_links() {
  local html="$1"
  # Extract all href values, strip quotes, skip parent directory and query strings
  echo "$html" | grep -o 'href="[^"?]*"' | sed 's/href="//;s/"$//' | grep -v '^\.\.' | grep -v '^/$'
}

# ── Recursive downloader ──────────────────────────────────────────────────────
# Args: $1 = remote path (no leading slash), $2 = local destination dir
download_folder() {
  local remote_path="$1"
  local local_dir="$2"
  local url="$BASE_URL/$remote_path/"

  local html
  html=$(curl -s --max-time 10 "$url")

  if [ -z "$html" ]; then
    log "  WARNING: No response from $url"
    return
  fi

  # Get all links in this directory
  local links
  links=$(parse_links "$html")

  if [ -z "$links" ]; then
    log "  (empty directory: $remote_path)"
    return
  fi

  while IFS= read -r link; do
    # Strip leading slash if present
    local clean_link="${link#/}"

    # Is it a directory (ends with /)?
    if [[ "$link" == */ ]]; then
      local subdir_name
      subdir_name=$(basename "${link%/}")
      download_folder "$clean_link" "$local_dir/$subdir_name"
    else
      # It's a file — check extension
      local filename
      filename=$(basename "$link")
      local ext="${filename:l}"  # lowercase

      # Only download video and image files
      if [[ "$ext" == *.mp4 || "$ext" == *.avi || "$ext" == *.mov || \
            "$ext" == *.jpg || "$ext" == *.jpeg || "$ext" == *.png ]]; then

        local dest_file="$local_dir/$filename"
        mkdir -p "$local_dir"

        if [ -f "$dest_file" ]; then
          log "  SKIP (exists): $filename"
        else
          log "  DOWNLOADING: $clean_link"
          if curl -s --max-time 300 --progress-bar \
                  -o "$dest_file" \
                  "$BASE_URL/$clean_link"; then
            local size
            size=$(du -sh "$dest_file" | cut -f1)
            log "  ✅ Saved: $dest_file ($size)"
          else
            log "  ❌ FAILED: $clean_link"
            rm -f "$dest_file"  # remove partial download
          fi
        fi
      fi
    fi
  done <<< "$links"
}

# ── Main download loop ────────────────────────────────────────────────────────
TOTAL_BEFORE=$(find "$BACKUP_ROOT" -type f | wc -l | tr -d ' ')

for folder in "${SOURCE_FOLDERS[@]}"; do
  log ""
  log "=== Backing up: $folder ==="
  local_dest="$BACKUP_ROOT/$folder"
  mkdir -p "$local_dest"
  download_folder "$DEVICE_PATH/$folder" "$local_dest"
done

TOTAL_AFTER=$(find "$BACKUP_ROOT" -type f | wc -l | tr -d ' ')
NEW_FILES=$((TOTAL_AFTER - TOTAL_BEFORE))

echo ""
log "============================================"
log "Backup complete"
log "New files downloaded : $NEW_FILES"
log "Total files on disk  : $TOTAL_AFTER"
log "Saved to             : $BACKUP_ROOT"
log "Log file             : $LOG_FILE"
log "============================================"
