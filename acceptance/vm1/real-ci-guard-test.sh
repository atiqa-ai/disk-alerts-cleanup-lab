#!/usr/bin/env bash
# Must run on VM1 while a real GitHub Actions Runner.Worker is executing.
set -Eeuo pipefail
(( EUID == 0 )) || { echo 'Use sudo' >&2; exit 1; }
[[ "$(hostname -s)" == ci-runner-lab ]] || { echo 'Wrong machine: VM1 only' >&2; exit 1; }
CFG=/etc/disk-lab/cleanup.conf
SCRIPT=/usr/local/sbin/disk-lab-cleanup
grep -qx 'ROLE=ci' "$CFG"
grep -qx 'THRESHOLD=80' "$CFG"
if ! pgrep -f '(^|/)Runner\.Worker([[:space:]]|$)' >/dev/null; then
  echo 'FAIL: No active CI worker. Cleanup not attempted.'
  exit 1
fi
TMP=$(mktemp /run/disk-lab-real-ci.XXXXXXXX)
trap 'rm -f -- "$TMP"' EXIT
sed 's/^THRESHOLD=80$/THRESHOLD=50/' "$CFG" > "$TMP"
echo '=== ACTIVE CI WORKER ==='
pgrep -af '(^|/)Runner\.Worker([[:space:]]|$)'
echo '=== CLEANUP GUARD ==='
RESULT=$(DISK_LAB_CONFIG="$TMP" "$SCRIPT" --apply)
printf '%s\n' "$RESULT"
grep -q 'Active GitHub Actions worker found. Cleanup skipped.' <<< "$RESULT"
grep -qx 'THRESHOLD=80' "$CFG"
echo 'PASS: Real CI worker protected; production config unchanged.'
