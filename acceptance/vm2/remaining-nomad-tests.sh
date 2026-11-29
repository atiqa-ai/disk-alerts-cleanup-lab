#!/usr/bin/env bash
set -Eeuo pipefail
MODE="${1:---verify}"
[[ "$(hostname -s)" == ubuntu-2 ]] || { echo 'ERROR: run only on Nomad VM2' >&2; exit 1; }
(( EUID == 0 )) || { echo 'ERROR: run with sudo' >&2; exit 1; }
CFG=/etc/disk-lab/cleanup.conf
CLEANUP=/usr/local/sbin/disk-lab-cleanup
TIMER=disk-lab-cleanup.timer
for s in 'ROLE=nomad' 'THRESHOLD=80' 'RETENTION=168h' 'JOURNAL_KEEP=7d'; do grep -qx "$s" "$CFG" || { echo "ERROR: missing $s" >&2; exit 1; }; done
[[ -f "$CLEANUP" ]] && grep -q 'NOMAD_ALLOCATION_GUARD_V1' "$CLEANUP" || { echo 'ERROR: first run patch-allocation-guard.sh' >&2; exit 1; }
check() {
  systemctl is-active --quiet nomad
  systemctl is-active --quiet docker
  systemctl is-active --quiet "$TIMER"
  systemctl is-enabled --quiet "$TIMER"
  [[ -d /opt/nomad/data/alloc ]]
  echo 'PASS: production config, Nomad, Docker, timer, allocation guard present'
}
TMP_CFG=''; TMP_ALLOC=''; TEST_CID=''; STOPPED=0
cleanup() {
  if [[ -n "$TEST_CID" ]]; then docker rm -f "$TEST_CID" >/dev/null 2>&1 || true; fi
  [[ -z "$TMP_ALLOC" ]] || rm -rf -- "$TMP_ALLOC"
  [[ -z "$TMP_CFG" ]] || rm -f -- "$TMP_CFG"
  if (( STOPPED )); then systemctl start "$TIMER" || echo 'FAIL: timer restoration failed' >&2; fi
}
trap cleanup EXIT
preflight() {
  check
  [[ -z "$(docker ps -q)" ]] || { echo 'SKIP: running Docker container' >&2; exit 3; }
  [[ -z "$(find /opt/nomad/data/alloc -mindepth 1 -maxdepth 1 -print -quit)" ]] || { echo 'SKIP: existing Nomad allocations; no cleanup' >&2; exit 3; }
  usage=$(df -P / | awk 'NR==2 {gsub(/%/,"",$5);print $5}')
  (( usage >= 50 && usage < 80 )) || { echo "ERROR: root usage ${usage}% outside 50-79% permitted window" >&2; exit 1; }
  CFG_HASH=$(sha256sum "$CFG" | awk '{print $1}')
  systemctl stop "$TIMER"; STOPPED=1
  TMP_CFG=$(mktemp /run/disk-lab-nomad-check.XXXXXXXX)
  sed 's/^THRESHOLD=80$/THRESHOLD=50/' "$CFG" > "$TMP_CFG"
  grep -qx 'THRESHOLD=50' "$TMP_CFG"
}
assert_production() {
  [[ "$(sha256sum "$CFG" | awk '{print $1}')" == "$CFG_HASH" ]] || { echo 'FAIL: production config changed' >&2; exit 1; }
  grep -qx 'THRESHOLD=80' "$CFG"
}
case "$MODE" in
  --verify) check; df -h /; echo 'Production threshold:'; grep '^THRESHOLD=' "$CFG" ;;
  --allocation-guard)
    preflight
    TMP_ALLOC=$(mktemp -d /run/disk-lab-fake-alloc.XXXXXXXX)
    touch "$TMP_ALLOC/example-alloc-marker"
    output=$(DISK_LAB_CONFIG="$TMP_CFG" DISK_LAB_TEST_ALLOC_DIR="$TMP_ALLOC" "$CLEANUP" --apply)
    printf '%s\n' "$output"
    grep -q 'Nomad allocation directory not empty. Cleanup skipped.' <<< "$output" || { echo 'FAIL: allocation guard did not skip' >&2; exit 1; }
    assert_production
    echo 'PASS: simulated nonempty allocation prevented cleanup (no live allocation touched)'
    ;;
  --container-guard)
    preflight
    docker image inspect alpine:3.20 >/dev/null 2>&1 || { echo 'SKIP: alpine:3.20 image not cached; manually pull it to run live-container guard' >&2; exit 3; }
    TEST_CID="disklab-guard-$$"
    docker run -d --pull=never --name "$TEST_CID" alpine:3.20 sleep 120 >/dev/null
    [[ "$(docker inspect -f '{{.State.Running}}' "$TEST_CID")" == true ]]
    output=$(DISK_LAB_CONFIG="$TMP_CFG" "$CLEANUP" --apply)
    printf '%s\n' "$output"
    grep -q 'Running Docker container(s) detected on Nomad client. Cleanup skipped.' <<< "$output" || { echo 'FAIL: container guard did not skip' >&2; exit 1; }
    [[ "$(docker inspect -f '{{.State.Running}}' "$TEST_CID")" == true ]]
    assert_production
    echo 'PASS: running container protected; no prune attempted'
    ;;
  --controlled-cleanup)
    preflight
    before=$(df -Pk / | awk 'NR==2 {print $4}')
    echo '=== BEFORE ==='; df -h /; docker system df; journalctl --disk-usage
    echo 'WARNING: this will delete eligible unused seven-day-old cache/images/archived journals'
    DISK_LAB_CONFIG="$TMP_CFG" "$CLEANUP" --apply
    after=$(df -Pk / | awk 'NR==2 {print $4}')
    echo '=== AFTER ==='; df -h /; docker system df; journalctl --disk-usage
    echo "Net available space gained: $((after-before)) KiB"
    assert_production
    echo 'PASS: threshold-lowered controlled cleanup executed; genuine 80%-triggered recovery NOT proven'
    ;;
  *) echo 'Usage: remaining-nomad-tests.sh --verify|--allocation-guard|--container-guard|--controlled-cleanup' >&2; exit 2 ;;
esac
