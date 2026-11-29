#!/usr/bin/env bash
set -Eeuo pipefail
[[ "$(hostname -s)" == ubuntu-2 ]] || { echo 'ERROR: run only on Nomad VM2' >&2; exit 1; }
(( EUID == 0 )) || { echo 'ERROR: run with sudo' >&2; exit 1; }
FILE=/usr/local/sbin/disk-lab-cleanup
[[ -f "$FILE" ]] || { echo 'ERROR: existing cleanup script missing' >&2; exit 1; }
grep -qx 'ROLE=nomad' /etc/disk-lab/cleanup.conf
grep -qx 'THRESHOLD=80' /etc/disk-lab/cleanup.conf
if grep -q 'NOMAD_ALLOCATION_GUARD_V1' "$FILE"; then
  echo 'PASS: Nomad allocation guard already installed. No change.'
  exit 0
fi
# Fail closed rather than patch an unrelated script version.
current=$(sha256sum "$FILE" | awk '{print $1}')
if [[ "$current" != '569d92dce7656dd480a97d6e45ac82547dd14afef1f60d83a1fea3bac2d34ebb' ]]; then
  echo 'ERROR: installed cleanup script differs from original Phase 3 ZIP. No changes made.' >&2
  echo 'Run: sudo sha256sum /usr/local/sbin/disk-lab-cleanup' >&2
  exit 1
fi
BACKUPS=/var/backups/disk-lab
install -d -m 700 "$BACKUPS"
BACKUP="$BACKUPS/nomad-cleanup-before-alloc-guard-$(date -u +%Y%m%dT%H%M%SZ).sh"
cp -a -- "$FILE" "$BACKUP"
# Atomic, syntax-checked insertion; never reinstall Nomad or cleanup timer.
TMP=$(mktemp /usr/local/sbin/.disk-lab-cleanup.XXXXXXXX)
trap 'rm -f -- "$TMP"' EXIT
python3 - "$FILE" "$TMP" <<'PY_PATCH'
from pathlib import Path
import sys
source = Path(sys.argv[1]).read_text()
needle = """  if [[ -n "$running_containers" ]]; then
    echo 'Running Docker container(s) detected on Nomad client. Cleanup skipped.'
    exit 0
  fi
"""
assert source.count(needle) == 1, 'Could not find unique Nomad guard insertion point'
block = """  # NOMAD_ALLOCATION_GUARD_V1: fail closed if Nomad tracks any allocations.
  ALLOC_DIR=/opt/nomad/data/alloc
  if [[ "$CONFIG" != /etc/disk-lab/cleanup.conf && -n "${DISK_LAB_TEST_ALLOC_DIR:-}" ]]; then
    ALLOC_DIR="$DISK_LAB_TEST_ALLOC_DIR"
  fi
  if [[ ! -d "$ALLOC_DIR" ]]; then
    echo 'Nomad allocation directory missing. Cleanup skipped.'
    exit 0
  fi
  if [[ -n "$(find "$ALLOC_DIR" -mindepth 1 -maxdepth 1 -print -quit)" ]]; then
    echo 'Nomad allocation directory not empty. Cleanup skipped.'
    exit 0
  fi
"""
Path(sys.argv[2]).write_text(source.replace(needle,needle+block,1))
PY_PATCH
chmod --reference="$FILE" "$TMP"
chown --reference="$FILE" "$TMP"
bash -n "$TMP"
# Ensure the required allocation checks appear exactly once in patched file.
grep -q 'NOMAD_ALLOCATION_GUARD_V1' "$TMP"
mv -f -- "$TMP" "$FILE"
echo 'PASS: Nomad allocation guard added; services unchanged.'
echo "Private rollback backup: $BACKUP"
