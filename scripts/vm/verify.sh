#!/usr/bin/env bash
set -Eeuo pipefail
if (( EUID != 0 )); then echo "Run with sudo; installed cleanup script is root-only." >&2; exit 1; fi
ROLE="${1:-}"
[[ "$ROLE" == ci || "$ROLE" == nomad ]] || { echo 'Usage: bash scripts/vm/verify.sh ci|nomad' >&2; exit 2; }
CONF=/etc/disk-lab/cleanup.conf
[[ -r "$CONF" ]] || { echo "Missing: $CONF" >&2; exit 1; }
grep -qx "ROLE=$ROLE" "$CONF" || { echo "Role mismatch in $CONF" >&2; exit 1; }
systemctl is-active --quiet docker
[[ "$ROLE" == ci ]] || systemctl is-active --quiet nomad
bash -n /usr/local/sbin/disk-lab-cleanup
/usr/local/sbin/disk-lab-cleanup --dry-run
systemctl is-active --quiet disk-lab-cleanup.timer
systemctl is-enabled --quiet disk-lab-cleanup.timer
echo 'Service state (oneshot normally inactive after success):'
systemctl show disk-lab-cleanup.service -p Result -p ExecMainStatus --no-pager
systemctl list-timers --all disk-lab-cleanup.timer
printf 'PASS: %s cleanup timer is active; actual deletion above threshold not verified by this check.\n' "$ROLE"
