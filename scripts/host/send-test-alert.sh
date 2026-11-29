#!/usr/bin/env bash
set -Eeuo pipefail
# Sends a SYNTHETIC alert to localhost Alertmanager API, never fills a disk.
# It validates Alertmanager -> Mattermost if a valid receiver is configured.
curl -fsS --max-time 5 http://127.0.0.1:9093/-/ready >/dev/null
python3 - <<'PY'
import datetime
import json
import urllib.request

now = datetime.datetime.now(datetime.timezone.utc)
start = now.isoformat(timespec="seconds").replace("+00:00", "Z")
end = (now + datetime.timedelta(minutes=5)).isoformat(timespec="seconds").replace("+00:00", "Z")
alerts = [{
  "labels": {
    "alertname": "DiskLabSyntheticTest",
    "job": "disk-lab-nodes",
    "lab_vm": "ci-runner",
    "severity": "warning",
    "instance": "192.168.122.83:9100"
  },
  "annotations": {
    "summary": "LAB TEST: disk alert pipeline",
    "description": "Synthetic test alert only. No disk capacity was consumed."
  },
  "startsAt": start,
  "endsAt": end,
}]
request = urllib.request.Request(
  "http://127.0.0.1:9093/api/v2/alerts",
  data=json.dumps(alerts).encode("utf-8"),
  headers={"Content-Type": "application/json"},
  method="POST",
)
with urllib.request.urlopen(request, timeout=10) as response:
  print("Synthetic alert HTTP status:", response.status)
print("Check the Mattermost #disk-alerts channel after the 15-second group wait.")
print("This bypasses Prometheus rule evaluation and does not validate the real 80%/90% conditions.")
PY
