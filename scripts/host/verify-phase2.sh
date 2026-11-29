#!/usr/bin/env bash
set -Eeuo pipefail

command -v curl >/dev/null
command -v python3 >/dev/null
printf 'Checking Prometheus readiness... '
curl -fsS --max-time 5 http://127.0.0.1:9090/-/ready >/dev/null && echo OK
printf 'Checking Alertmanager readiness... '
curl -fsS --max-time 5 http://127.0.0.1:9093/-/ready >/dev/null && echo OK

curl -fsS --max-time 10 http://127.0.0.1:9090/api/v1/alertmanagers | python3 -c '
import json,sys
x=json.load(sys.stdin)
a=x["data"].get("activeAlertmanagers",[])
assert any("127.0.0.1:9093" in y["url"] for y in a), "Alertmanager endpoint not active"
print("PASS: Prometheus forwards alerts to 127.0.0.1:9093")
'
curl -fsS --max-time 10 http://127.0.0.1:9090/api/v1/targets | python3 -c '
import json,sys
x=json.load(sys.stdin)
items=x["data"]["activeTargets"]
by={(y["labels"].get("job"),y["labels"].get("lab_vm","-")):y["health"] for y in items}
expected=[("disk-lab-nodes","ci-runner"),("disk-lab-nodes","nomad-client"),("nomad","-"),("prometheus","-")]
for key in expected:
    status=by.get(key, "MISSING")
    print(f"{key[0]:16s} {key[1]:15s} {status}")
assert all(by.get(key)=="up" for key in expected), "Some required targets not UP"
print("PASS: all four monitoring targets UP")
'
curl -fsS --max-time 10 http://127.0.0.1:9090/api/v1/rules | python3 -c '
import json,sys
x=json.load(sys.stdin)
alerts={r["name"] for group in x["data"]["groups"] for r in group["rules"] if r["type"]=="alerting"}
need={"DiskUsageWarning","DiskUsageCritical","DiskFullPredicted24Hours"}
print("Rules:", ", ".join(sorted(alerts & need)))
assert need <= alerts, "One or more disk-lab alert rules missing"
print("PASS: all three disk alert rules loaded")
'
if command -v amtool >/dev/null && [[ -r /etc/prometheus/alertmanager.yml ]]; then
  amtool check-config /etc/prometheus/alertmanager.yml
  if grep -q 'receiver: disk-lab-pending' /etc/prometheus/alertmanager.yml; then
    echo 'PENDING: Mattermost routing not yet configured. No notifications will be delivered.'
    exit 2
  fi
  if grep -q 'receiver: mattermost-disk-lab' /etc/prometheus/alertmanager.yml; then
    echo 'CONFIGURED: Mattermost routing installed. Confirm delivery manually with a test alert.'
  else
    echo 'UNKNOWN: Alertmanager receiver does not match this lab package.'
    exit 2
  fi
fi
