#!/usr/bin/env bash
set -Eeuo pipefail
[[ "$(hostname -s)" == 'ci-runner-lab' ]] || { echo 'ERROR: run only on VM1 CI Runner' >&2; exit 1; }
(( EUID == 0 )) || { echo 'ERROR: run with sudo' >&2; exit 1; }
CFG=/etc/disk-lab/cleanup.conf
SCRIPT=/usr/local/sbin/disk-lab-cleanup
TIMER=disk-lab-cleanup.timer
for s in 'ROLE=ci' 'THRESHOLD=80' 'RETENTION=168h' 'JOURNAL_KEEP=7d'; do grep -qx "$s" "$CFG" || { echo "ERROR: unexpected config: $s" >&2; exit 1; }; done
systemctl is-active --quiet docker
systemctl is-active --quiet "$TIMER"
systemctl is-active --quiet actions.runner.atiqa-ai-disk-alerts-cleanup-lab.ci-runner-lab.service
[[ -f "$SCRIPT" ]]
if pgrep -f '(^|/)Runner\.Worker([[:space:]]|$)' >/dev/null; then echo 'SKIP: real CI job active; retry after it finishes' >&2; exit 3; fi
[[ -z "$(docker ps -q)" ]] || { echo 'SKIP: running Docker containers' >&2; exit 3; }
usage=$(df -P / | awk 'NR==2 {gsub(/%/, "", $5);print $5}')
(( usage >= 50 && usage < 80 )) || { echo "ERROR: unexpected disk usage ${usage}% (require 50..79%)" >&2; exit 1; }
before=$(sha256sum "$CFG" | awk '{print $1}')
TEMP_CONFIG=''; GUARD_PID=''; TIMER_STOPPED=0
restore() {
  if [[ -n "$GUARD_PID" ]]; then kill "$GUARD_PID" 2>/dev/null || true; wait "$GUARD_PID" 2>/dev/null || true; fi
  [[ -z "$TEMP_CONFIG" ]] || rm -f -- "$TEMP_CONFIG"
  if (( TIMER_STOPPED )); then systemctl start "$TIMER" || echo 'FAIL: timer restoration failed' >&2; fi
}
trap restore EXIT
systemctl stop "$TIMER"; TIMER_STOPPED=1
TEMP_CONFIG=$(mktemp /run/disk-lab-guard.XXXXXXXX)
sed 's/^THRESHOLD=80$/THRESHOLD=50/' "$CFG" > "$TEMP_CONFIG"
[[ "$(sha256sum "$CFG" | awk '{print $1}')" == "$before" ]]
# Only a simulated process. No legitimate CI job is started and no Docker objects are pruned.
bash -c 'exec -a /usr/local/bin/Runner.Worker sleep 90' & GUARD_PID=$!
sleep 1
pgrep -f '(^|/)Runner\.Worker([[:space:]]|$)' >/dev/null || { echo 'FAIL: simulated worker not visible'; exit 1; }
result=$(DISK_LAB_CONFIG="$TEMP_CONFIG" "$SCRIPT" --apply)
printf '%s\n' "$result"
grep -q 'Active GitHub Actions worker found. Cleanup skipped.' <<< "$result" || { echo 'FAIL: guard did not skip'; exit 1; }
[[ "$(sha256sum "$CFG" | awk '{print $1}')" == "$before" ]]
[[ -z "$(docker ps -q)" ]]
echo 'PASS: simulated CI worker blocked cleanup; production config unchanged.'
