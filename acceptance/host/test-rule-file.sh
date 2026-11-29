#!/usr/bin/env bash
set -Eeuo pipefail
[[ "$(hostname -s)" == 'mavkaaa-R14P-Series' ]] || { echo 'ERROR: Run only on physical host' >&2; exit 1; }
RULES="$HOME/projects/nomad-monitoring/config/prometheus/disk-lab-alerts.yml"
[[ -r "$RULES" ]] || { echo "ERROR: existing Prometheus rules not found at $RULES" >&2; exit 1; }
work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
python3 "$(dirname "$0")/generate-rule-tests.py" "$RULES" "$work/rules.test.yml"
chmod 755 "$work"; chmod 644 "$work/rules.test.yml"
echo "Testing existing rule file with prom/prometheus:v3.13.5; no services modified."
sudo docker image inspect prom/prometheus:v3.13.5 >/dev/null || { echo 'ERROR: Prometheus image not present locally' >&2; exit 1; }
sudo docker run --rm --pull=never --entrypoint /bin/promtool \
  -v "$(realpath "$RULES"):/rules/disk-lab-alerts.yml:ro" \
  -v "$work:/tests:ro" \
  prom/prometheus:v3.13.5 test rules /tests/rules.test.yml
