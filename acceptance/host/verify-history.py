#!/usr/bin/env python3
"""Read-only historical real-alert evidence check; no metrics or alerts are modified."""
import json, urllib.parse, urllib.request
BASE='http://127.0.0.1:9090'
def query(q):
    url=BASE+'/api/v1/query?'+urllib.parse.urlencode({'query':q})
    with urllib.request.urlopen(url,timeout=15) as r:
        result=json.load(r)
    if result.get('status')!='success':
        raise RuntimeError(result)
    return result['data']['result']
for alert in ['DiskUsageWarning','DiskUsageCritical','DiskFullPredicted24Hours']:
    expr=f'max_over_time(ALERTS{{job="disk-lab-nodes",lab_vm="ci-runner",alertname="{alert}",alertstate="firing"}}[24h])'
    values=query(expr)
    confirmed=any(float(x['value'][1])>0 for x in values)
    print(f'{alert}:', 'HISTORICAL FIRING CONFIRMED' if confirmed else 'NOT SHOWN in 24-hour query')
print('NOTE: Historical Prometheus firing != Mattermost delivery. Compare channel separately.')
print('NOTE: Prometheus history might not exist before startup/retention; no data is not a failure proof.')
