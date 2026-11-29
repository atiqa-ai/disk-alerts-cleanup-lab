#!/usr/bin/env bash
# Run on VM2 after starting the dedicated Nomad job from the physical host.
set -Eeuo pipefail
(( EUID == 0 )) || { echo 'ERROR: sudo required' >&2; exit 1; }
[[ "$(hostname -s)" == 'ubuntu-2' ]] || { echo 'ERROR: VM2 only' >&2; exit 1; }
CFG=/etc/disk-lab/cleanup.conf
for line in ROLE=nomad THRESHOLD=80 RETENTION=168h JOURNAL_KEEP=7d; do
  grep -qx "$line" "$CFG" || { echo "ERROR: $line missing"; exit 1; }
done
systemctl is-active --quiet nomad
systemctl is-active --quiet docker
systemctl is-active --quiet disk-lab-cleanup.timer
grep -q NOMAD_ALLOCATION_GUARD_V1 /usr/local/sbin/disk-lab-cleanup
[[ -d /opt/nomad/data/alloc ]] || { echo 'ERROR: missing alloc directory' >&2; exit 1; }
alloc_before=$(find /opt/nomad/data/alloc -mindepth 1 -maxdepth 1 -printf '%f\n' | sort)
[[ -n "$alloc_before" ]] || { echo 'ERROR: no REAL Nomad allocation directory on VM2' >&2; exit 1; }
containers_before=$(docker ps -q | sort)
[[ -n "$containers_before" ]] || { echo 'ERROR: no running Docker container. Start test job on host first.' >&2; exit 1; }
sha=$(sha256sum "$CFG" | awk '{print $1}')
tmp=$(mktemp /run/disk-lab-real-nomad.XXXXXXXX)
trap 'rm -f -- "$tmp"' EXIT
sed 's/^THRESHOLD=80$/THRESHOLD=50/' "$CFG" > "$tmp"
grep -qx THRESHOLD=50 "$tmp"
echo '=== REAL NOMAD ALLOCATION(S) PRESENT ==='
printf '%s\n' "$alloc_before"
echo '=== RUNNING CONTAINERS BEFORE ==='
docker ps --format 'table {{.Names}}\t{{.Image}}\t{{.Status}}'
output=$(DISK_LAB_CONFIG="$tmp" /usr/local/sbin/disk-lab-cleanup --apply)
printf '%s\n' "$output"
grep -q 'Cleanup skipped.' <<< "$output" || { echo 'FAIL: running workload did not trigger skip' >&2; exit 1; }
[[ "$alloc_before" == "$(find /opt/nomad/data/alloc -mindepth 1 -maxdepth 1 -printf '%f\n' | sort)" ]] || {
  echo 'FAIL: allocation directories changed' >&2; exit 1;
}
[[ "$containers_before" == "$(docker ps -q | sort)" ]] || { echo 'FAIL: running container set changed' >&2; exit 1; }
[[ "$sha" == "$(sha256sum "$CFG" | awk '{print $1}')" ]] || { echo 'FAIL: production config changed' >&2; exit 1; }
grep -qx THRESHOLD=80 "$CFG"
echo 'PASS: active REAL Nomad job/container survived; cleanup skipped; production config unchanged.'
echo 'Next: on host check the Nomad job status, then stop only the dedicated test job.'
