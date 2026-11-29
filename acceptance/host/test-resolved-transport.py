#!/usr/bin/env python3
"""Synthetic firing->resolved notification check without modifying disk/Prometheus configuration.

Counter deltas are aggregate; manually verify the unique message in Mattermost.
"""
import datetime as dt
import json
import re
import time
import urllib.request
import uuid

BASE = 'http://127.0.0.1:9093'

def counters():
    with urllib.request.urlopen(BASE+'/metrics',timeout=10) as r:
        body=r.read().decode()
    t=re.search(r'^alertmanager_notifications_total\{integration="slack"\}\s+(\S+)',body,re.M)
    fs=re.findall(r'^alertmanager_notifications_failed_total\{integration="slack",reason="[^"]+"\}\s+(\S+)',body,re.M)
    if not t or not fs: raise RuntimeError('Slack-compatible notifier metrics unavailable')
    return (float(t.group(1)),sum(map(float,fs)))

now=dt.datetime.now(dt.timezone.utc)
name='DiskLabResolveCheck'+uuid.uuid4().hex[:8]
message=[{'labels':{'alertname':name,'job':'disk-lab-nodes','lab_vm':'ci-runner','severity':'warning'},
          'annotations':{'summary':'Synthetic FIRING/RESOLVED notification acceptance',
                         'description':'Transport-only test, not a real disk alert'},
          'startsAt':now.isoformat(),
          'endsAt':(now+dt.timedelta(seconds=65)).isoformat()}]
before=counters()
req=urllib.request.Request(BASE+'/api/v2/alerts',data=json.dumps(message).encode(),
                           headers={'Content-Type':'application/json'},method='POST')
with urllib.request.urlopen(req,timeout=10) as r:
    if r.status!=200: raise RuntimeError(f'Alert not accepted: {r.status}')
print('Unique test alert:',name)
print('Inspect Mattermost #disk-alerts for [FIRING] and [RESOLVED] messages with this name.')
print('Alert expires after 65 seconds; checking aggregate notifier counters for up to 180 seconds.')
deadline=time.monotonic()+180
while time.monotonic()<deadline:
    time.sleep(5)
    current=counters()
    if current[0]-before[0]>=2:
        break
print('Additional Slack-compatible notification attempts:',int(current[0]-before[0]))
print('Additional Slack-compatible notification failures:',int(current[1]-before[1]))
if current[1]>before[1]: raise SystemExit('FAIL: notifier reported delivery errors; inspect alertmanager logs')
if current[0]-before[0]>=2:
    print('PASS: at least two notifier sends observed (aggregate counters).')
else:
    print('INCOMPLETE: fewer than two sends observed in timeframe; check grouping, expiry, server logs.')
print('FINAL MANUAL CHECK REQUIRED: both unique FIRING and RESOLVED messages in Mattermost.')
