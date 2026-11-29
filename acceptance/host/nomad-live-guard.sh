#!/usr/bin/env bash
# Host-side control of ONE dedicated 20-minute Nomad test job. Never stops unrelated jobs.
set -Eeuo pipefail
[[ "$(hostname -s)" == 'mavkaaa-R14P-Series' ]] || { echo 'ERROR: run on physical host' >&2; exit 1; }
mode="${1:-}"; [[ "$mode" == start || "$mode" == verify || "$mode" == stop ]] || {
  echo 'Usage: bash nomad-live-guard.sh start|verify|stop' >&2; exit 2;
}
JOB=disk-lab-guard-e2e
HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
export NOMAD_ADDR=http://127.0.0.1:4646
# Do not affect Nomad jobs owned by existing monitoring services.
case "$mode" in
  start)
    if nomad job status "$JOB" >/dev/null 2>&1; then
      echo 'ERROR: test job ID already exists; inspect before proceeding' >&2; exit 1
    fi
    python3 - <<'PY'
import json,urllib.request
with urllib.request.urlopen('http://127.0.0.1:4646/v1/nodes',timeout=7) as r:
    nodes=json.load(r)
found=[n for n in nodes if n.get('Name')=='ubuntu-2' and str(n.get('Status')).lower()=='ready']
if len(found)!=1:
    raise SystemExit('ERROR: expected exactly one ready Nomad node named ubuntu-2; inspect nomad node status')
print('PASS: ready Nomad client:', found[0]['Name'], 'ID:', found[0]['ID'])
PY
    nomad job validate "$HERE/nomad-live-guard.nomad.hcl"
    nomad job run -detach "$HERE/nomad-live-guard.nomad.hcl"
    echo 'Job submitted. Use: bash nomad-live-guard.sh verify'
    ;;
  verify)
    python3 - <<'PY'
import json,urllib.request
base='http://127.0.0.1:4646/v1/'
def get(path):
    with urllib.request.urlopen(base+path,timeout=7) as r: return json.load(r)
nodes=get('nodes')
node=next((n for n in nodes if n.get('Name')=='ubuntu-2'),None)
if node is None: raise SystemExit('FAIL: ubuntu-2 not registered')
allocs=get('job/disk-lab-guard-e2e/allocations')
for a in allocs:
    print('Allocation:',a['ID'],'Node:',a.get('NodeID'),'ClientStatus:',a.get('ClientStatus'))
active=[a for a in allocs if a.get('NodeID')==node['ID'] and a.get('ClientStatus')=='running']
if len(active)!=1: raise SystemExit('NOT YET VERIFIED: expected one running allocation on ubuntu-2')
print('PASS: dedicated real Nomad allocation running on correct VM2 node')
PY
    ;;
  stop)
    echo 'Stopping ONLY job disk-lab-guard-e2e; existing project and monitoring jobs untouched.'
    nomad job stop -purge "$JOB"
    echo 'Job stop requested. Nomad may keep allocation directories until its own GC.'
    echo 'Do not delete /opt/nomad/data/alloc manually.'
    ;;
esac
