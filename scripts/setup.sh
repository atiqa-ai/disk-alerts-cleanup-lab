#!/usr/bin/env bash
# One-command cleanup deployment on the appropriate existing VM.
set -Eeuo pipefail
ROLE="${1:-}"
if [[ "$ROLE" != ci && "$ROLE" != nomad ]]; then
  echo 'Usage: sudo bash scripts/setup.sh ci|nomad' >&2
  exit 2
fi
(( EUID == 0 )) || { echo 'Run with sudo' >&2; exit 1; }
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
bash "$ROOT/scripts/vm/install.sh" "$ROLE"
bash "$ROOT/scripts/vm/verify.sh" "$ROLE"
echo 'PASS: cleanup installed and verified. See docs/TESTING.md for acceptance; no load test was run.'
