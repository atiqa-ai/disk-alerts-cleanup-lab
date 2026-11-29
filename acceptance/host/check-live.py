#!/usr/bin/env python3
"""Read-only Phase 2 verification. Run on physical Prometheus host."""
import json
from urllib.request import urlopen
from urllib.parse import urlencode
from pathlib import Path
import socket

if socket.gethostname() != 'mavkaaa-R14P-Series':
    raise SystemExit('ERROR: run on physical Ubuntu host')

BASE='http://127.0.0.1:9090'
def get(path, params=None):
    uri=BASE+path+('?' + urlencode(params) if params else '')
    with urlopen(uri,timeout=12) as f: return json.load(f)

for name,port in [('Prometheus',9090),('Alertmanager',9093)]:
    with urlopen(f'http://127.0.0.1:{port}/-/ready',timeout=5) as f:
        assert f.status==200
        print('PASS readiness:',name)
active=get('/api/v1/alertmanagers')['data']['activeAlertmanagers']
assert any('127.0.0.1:9093' in a['url'] for a in active)
print('PASS Prometheus -> Alertmanager connected')
by={ (t['labels'].get('job'),t['labels'].get('lab_vm','-')):t['health']
     for t in get('/api/v1/targets')['data']['activeTargets'] }
expected=[('disk-lab-nodes','ci-runner'),('disk-lab-nodes','nomad-client'),('nomad','-'),('prometheus','-')]
for key in expected:
    print('Target:',key,'=',by.get(key,'MISSING'))
assert all(by.get(x)=='up' for x in expected),'Some scrape targets not UP'
allrules=[r for g in get('/api/v1/rules')['data']['groups'] for r in g['rules']]
for name in ('DiskUsageWarning','DiskUsageCritical','DiskFullPredicted24Hours'):
    rule=next((r for r in allrules if r.get('name')==name),None)
    assert rule and rule.get('health')=='ok', 'Rule missing/unhealthy: '+name
    print('Rule:',name,'state:',rule.get('state'),'health:',rule.get('health'))
labels='{job="disk-lab-nodes",mountpoint="/",fstype="ext4"}'
expressions={
'Current usage (%)': '100*(1-node_filesystem_avail_bytes'+labels+'/node_filesystem_size_bytes'+labels+')',
'Prediction, 24h from now (GiB)': 'predict_linear(node_filesystem_avail_bytes'+labels+'[6h],86400)/1073741824'
}
for name,query in expressions.items():
    print(name)
    for x in get('/api/v1/query',{'query':query})['data']['result']:
        print(' ',x['metric'].get('lab_vm','?'),x['value'][1])
print('PASS: phase2 live health (does NOT prove real alert delivery)')
