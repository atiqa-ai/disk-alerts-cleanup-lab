#!/usr/bin/env bash
# Acceptance test of the EXISTING production cleanup service (actual THRESHOLD=80).
# Creates ONE disposable file on the guest root filesystem; never changes installed configs.
set -Eeuo pipefail
ROLE="${1:?Usage: production_threshold.sh ci|nomad [--observe-warning]}"
OBSERVE="${2:-}"
case "$ROLE" in ci) EXPECTED_HOST=ci-runner-lab ;; nomad) EXPECTED_HOST=ubuntu-2 ;; *) echo 'ERROR: invalid role' >&2; exit 2;; esac
[[ "$OBSERVE" == '' || "$OBSERVE" == '--observe-warning' ]] || { echo 'ERROR: invalid option' >&2; exit 2; }
(( EUID == 0 )) || { echo 'ERROR: run with sudo' >&2; exit 1; }
[[ "$(hostname -s)" == "$EXPECTED_HOST" ]] || { echo "ERROR: expected $EXPECTED_HOST" >&2; exit 1; }
CFG=/etc/disk-lab/cleanup.conf
FILE=/var/lib/disk-lab-test/phase3-production-80.bin
TIMER=disk-lab-cleanup.timer
SERVICE=disk-lab-cleanup.service
for line in "ROLE=$ROLE" 'THRESHOLD=80' 'RETENTION=168h' 'JOURNAL_KEEP=7d'; do
  grep -qx "$line" "$CFG" || { echo "ERROR: production config missing $line" >&2; exit 1; }
done
systemctl is-active --quiet docker
systemctl is-active --quiet "$TIMER"
systemctl is-enabled --quiet "$TIMER"
if [[ "$ROLE" == ci ]]; then
  systemctl is-active --quiet actions.runner.atiqa-ai-disk-alerts-cleanup-lab.ci-runner-lab.service
  if pgrep -f '(^|/)Runner\.Worker([[:space:]]|$)' >/dev/null; then
    echo 'ERROR: active CI worker; refusing disk-fill test' >&2; exit 1
  fi
else
  systemctl is-active --quiet nomad
  [[ -d /opt/nomad/data/alloc ]] || { echo 'ERROR: Nomad allocation directory absent'; exit 1; }
  [[ -z "$(find /opt/nomad/data/alloc -mindepth 1 -maxdepth 1 -print -quit)" ]] || {
    echo 'ERROR: Nomad allocation directory NOT EMPTY; do not delete it. Test blocked safely.' >&2; exit 1;
  }
  grep -q NOMAD_ALLOCATION_GUARD_V1 /usr/local/sbin/disk-lab-cleanup || {
    echo 'ERROR: VM2 allocation guard patch absent' >&2; exit 1;
  }
fi
[[ -z "$(docker ps -q)" ]] || { echo 'ERROR: running Docker container; refusing test' >&2; exit 1; }
[[ ! -e "$FILE" && ! -L "$FILE" ]] || { echo 'ERROR: test file already exists; inspect manually first' >&2; exit 1; }
[[ ! -L /var/lib/disk-lab-test ]] || { echo 'ERROR: test directory is a symlink' >&2; exit 1; }
mkdir -p -m 700 /var/lib/disk-lab-test
[[ "$(stat -c %u /var/lib/disk-lab-test)" == 0 ]] || { echo 'ERROR: test directory not owned by root' >&2; exit 1; }
[[ "$(stat -c %d /)" == "$(stat -c %d /var/lib/disk-lab-test)" ]] || {
  echo 'ERROR: test directory is not on root filesystem' >&2; exit 1;
}
CFG_SHA=$(sha256sum "$CFG" | awk '{print $1}')
DID_STOP=0
finish() {
  local status=$?
  trap - EXIT
  # Only the disposable file with this exact path may be removed.
  if [[ -f "$FILE" && ! -L "$FILE" ]]; then rm -f -- "$FILE" || status=1; fi
  if (( DID_STOP )); then systemctl start "$TIMER" || status=1; fi
  echo '=== POST-TEST RECOVERY ==='
  df -h / || status=1
  systemctl is-active --quiet "$TIMER" || status=1
  systemctl is-enabled --quiet "$TIMER" || status=1
  grep -qx THRESHOLD=80 "$CFG" || status=1
  [[ "$CFG_SHA" == "$(sha256sum "$CFG" | awk '{print $1}')" ]] || status=1
  if (( status == 0 )); then
    echo 'PASS: cleanup service executed with real 80% configuration; temporary file removed; timer restored.'
    echo 'NOTE: this is a manual systemctl service invocation, NOT proof of a natural hourly timer event.'
  else
    echo 'FAIL: examine recovery output; no other data was intentionally removed by the test harness.' >&2
  fi
  exit "$status"
}
trap finish EXIT
# Prevent timer from starting a concurrent clean pass while the test file is allocated.
systemctl stop "$TIMER"
DID_STOP=1
# No production configuration modifications or temp threshold override are used.
python3 - "$FILE" <<'PY'
import os, sys
p = sys.argv[1]
fs = os.statvfs('/')
bs = fs.f_frsize
total = fs.f_blocks * bs
avail = fs.f_bavail * bs
usage = 100 * (1 - avail / total)
target = 80.8
reserve = 2 * 1024**3
required_free = int(total * (1 - target / 100))
if not (30 <= usage < 75):
    raise SystemExit(f'ERROR: unexpected baseline disk usage {usage:.1f}%, refused')
if required_free < reserve or avail < required_free:
    raise SystemExit('ERROR: insufficient 2 GiB safety reserve or disk already near target')
amount = avail - required_free
if amount <= 0 or amount > 12 * 1024**3:
    raise SystemExit('ERROR: unsafe required allocation size')
fd = os.open(p, os.O_CREAT | os.O_EXCL | os.O_RDWR | os.O_NOFOLLOW, 0o600)
try:
    os.posix_fallocate(fd, 0, amount)
    os.fsync(fd)
finally:
    os.close(fd)
print(f'Created exclusive disposable file: {p}')
print(f'Allocated GiB: {amount / 1024**3:.2f}; reserve at target: {required_free / 1024**3:.2f} GiB')
PY
ACTUAL=$(df -P / | awk 'NR==2{gsub(/%/,"",$5); print $5}')
if (( ACTUAL < 80 || ACTUAL > 83 )); then
  echo "ERROR: disk usage ${ACTUAL}% outside expected safe test range 80%-83%" >&2
  exit 1
fi
echo "Root disk at ${ACTUAL}% (production threshold 80%)."
if [[ "$OBSERVE" == '--observe-warning' ]]; then
  echo 'Holding condition 180 seconds for Prometheus warning; file remains within 2 GiB reserve.'
  sleep 180
  ACTUAL=$(df -P / | awk 'NR==2{gsub(/%/,"",$5); print $5}')
  (( ACTUAL >= 80 && ACTUAL <= 83 )) || { echo 'ERROR: disk changed unexpectedly, aborting' >&2; exit 1; }
fi
START_TIME=$(date -u '+%Y-%m-%d %H:%M:%S UTC')
echo '=== PRODUCTION SERVICE INVOCATION ==='
systemctl start "$SERVICE"
result=$(systemctl show "$SERVICE" -p Result --value)
exitcode=$(systemctl show "$SERVICE" -p ExecMainStatus --value)
echo "Service result=$result exit=$exitcode"
[[ "$result" == success && "$exitcode" == 0 ]] || { echo 'ERROR: systemd cleanup service failed' >&2; exit 1; }
log=$(journalctl -u "$SERVICE" --since "$START_TIME" --no-pager -o cat)
printf '%s\n' "$log" | tail -n 30
# There must be evidence of actual prune path, NOT just skipped execution.
grep -q 'Starting guarded cleanup.' <<< "$log" || {
  echo 'FAIL: no guarded cleanup execution at production threshold found in service logs' >&2; exit 1
}
echo 'PASS: real installed systemd service entered guarded cleanup path at THRESHOLD=80.'
