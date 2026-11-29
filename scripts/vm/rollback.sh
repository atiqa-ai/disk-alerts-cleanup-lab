#!/usr/bin/env bash
set -Eeuo pipefail
BACKUP="${1:-}"
if (( EUID != 0 )) || [[ -z "$BACKUP" || ! -d "$BACKUP/files" || "$BACKUP" != /var/backups/disk-lab/* ]]; then
  echo 'Usage: sudo bash scripts/vm/rollback.sh /var/backups/disk-lab/<backup-dir>' >&2
  exit 2
fi
systemctl stop disk-lab-cleanup.timer 2>/dev/null || true
TARGETS=(
  /usr/local/sbin/disk-lab-cleanup
  /etc/disk-lab/cleanup.conf
  /etc/systemd/system/disk-lab-cleanup.service
  /etc/systemd/system/disk-lab-cleanup.timer
)
for target in "${TARGETS[@]}"; do
  rel=${target#/}
  if [[ -e "$BACKUP/files/$rel" ]]; then
    install -d -m 0755 "$(dirname "$target")"
    cp -a "$BACKUP/files/$rel" "$target"
  elif [[ -e "$BACKUP/absent/$rel" ]]; then
    rm -f -- "$target"
  else
    echo "Missing backup record for $target — refusing to continue" >&2
    exit 1
  fi
done
systemctl daemon-reload
if [[ $(cat "$BACKUP/timer-was-enabled") == yes ]]; then
  systemctl enable disk-lab-cleanup.timer
else
  systemctl disable disk-lab-cleanup.timer 2>/dev/null || true
fi
if [[ $(cat "$BACKUP/timer-was-active") == yes ]]; then
  systemctl start disk-lab-cleanup.timer
fi
echo "Restored previous VM cleanup configuration from $BACKUP"
