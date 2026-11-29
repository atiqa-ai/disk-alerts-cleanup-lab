#!/usr/bin/env bash
set -Eeuo pipefail

ROLE="${1:-}"
if [[ "$ROLE" != ci && "$ROLE" != nomad ]]; then
  echo 'Usage: sudo bash scripts/vm/install.sh ci|nomad' >&2
  exit 2
fi
if (( EUID != 0 )); then
  echo 'Run with sudo.' >&2
  exit 1
fi
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
HOST=$(hostname -s)
EXPECTED=ci-runner-lab
[[ "$ROLE" == nomad ]] && EXPECTED=ubuntu-2
if [[ "$HOST" != "$EXPECTED" ]]; then
  echo "REFUSED: role '$ROLE' is for '$EXPECTED', not '$HOST'." >&2
  exit 1
fi
for command in bash df docker flock journalctl systemctl systemd-analyze; do
  command -v "$command" >/dev/null || { echo "Missing: $command" >&2; exit 1; }
done
systemctl is-active --quiet docker || { echo 'Docker must be active.' >&2; exit 1; }
if [[ "$ROLE" == nomad ]]; then
  systemctl is-active --quiet nomad || { echo 'Nomad must be active on VM2.' >&2; exit 1; }
fi
bash -n "$ROOT/bin/disk-lab-cleanup"
if systemctl is-active --quiet disk-lab-cleanup.service; then
  echo 'Cleanup service is currently running. Retry when it finishes.' >&2
  exit 1
fi

BACKUP="/var/backups/disk-lab/${ROLE}-$(date -u +%Y%m%dT%H%M%SZ)-$$"
install -d -m 0700 "$BACKUP/files"
TARGETS=(
  /usr/local/sbin/disk-lab-cleanup
  /etc/disk-lab/cleanup.conf
  /etc/systemd/system/disk-lab-cleanup.service
  /etc/systemd/system/disk-lab-cleanup.timer
)
for target in "${TARGETS[@]}"; do
  rel=${target#/}
  if [[ -e "$target" ]]; then
    mkdir -p "$BACKUP/files/$(dirname "$rel")"
    cp -a "$target" "$BACKUP/files/$rel"
  else
    mkdir -p "$BACKUP/absent/$(dirname "$rel")"
    : > "$BACKUP/absent/$rel"
  fi
done
systemctl is-enabled --quiet disk-lab-cleanup.timer && echo yes > "$BACKUP/timer-was-enabled" || echo no > "$BACKUP/timer-was-enabled"
systemctl is-active --quiet disk-lab-cleanup.timer && echo yes > "$BACKUP/timer-was-active" || echo no > "$BACKUP/timer-was-active"

rollback_on_failure() {
  echo "Installation failed; restoring backup: $BACKUP" >&2
  bash "$ROOT/scripts/vm/rollback.sh" "$BACKUP" || echo 'Automatic rollback also failed; inspect manually.' >&2
}
trap rollback_on_failure ERR
systemctl stop disk-lab-cleanup.timer 2>/dev/null || true

install -d -m 0755 /etc/disk-lab
install -m 0750 -o root -g root "$ROOT/bin/disk-lab-cleanup" /usr/local/sbin/disk-lab-cleanup
# Select the correct role config without relying on string substitutions.
if [[ "$ROLE" == ci ]]; then
  CONF="$ROOT/config/cleanup/ci-runner.conf"
else
  CONF="$ROOT/config/cleanup/nomad-client.conf"
fi
install -m 0644 -o root -g root "$CONF" /etc/disk-lab/cleanup.conf
install -m 0644 -o root -g root "$ROOT/config/systemd/disk-lab-cleanup.service" /etc/systemd/system/disk-lab-cleanup.service
install -m 0644 -o root -g root "$ROOT/config/systemd/disk-lab-cleanup.timer" /etc/systemd/system/disk-lab-cleanup.timer
systemd-analyze verify /etc/systemd/system/disk-lab-cleanup.service /etc/systemd/system/disk-lab-cleanup.timer
systemctl daemon-reload
/usr/local/sbin/disk-lab-cleanup --dry-run
systemctl enable --now disk-lab-cleanup.timer
systemctl is-enabled --quiet disk-lab-cleanup.timer
systemctl is-active --quiet disk-lab-cleanup.timer
trap - ERR

echo "SUCCESS: role '$ROLE' installed on '$HOST'"
echo "Backup directory: $BACKUP"
echo 'Timer:'
systemctl list-timers --all disk-lab-cleanup.timer
