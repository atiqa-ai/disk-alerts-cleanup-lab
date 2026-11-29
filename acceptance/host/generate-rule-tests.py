#!/usr/bin/env python3
"""Generate Prometheus rule unit tests from the actual rule file's annotations."""
import sys, json, re
from pathlib import Path
source=Path(sys.argv[1]).read_text()
out=Path(sys.argv[2])

def annotation(name,key):
    block=re.search(r'(?ms)^[ \t]*- alert:[ \t]*'+re.escape(name)+r'[ \t]*$(.*?)(?=^[ \t]*- alert:|\Z)',source)
    if not block: raise ValueError('Missing rule '+name)
    field=re.search(r'(?m)^[ \t]*'+key+r':[ \t]*(.+)$',block.group(1))
    if not field: raise ValueError('Missing annotation '+name+'/'+key)
    text=field.group(1).strip().strip('"').strip("'")
    return re.sub(r'\{\{\s*\$labels\.lab_vm\s*\}\}', 'ci-runner', text)

def expected(name,sev):
    labs='''          - exp_labels:
              job: disk-lab-nodes
              lab_vm: ci-runner
              mountpoint: "/"
              fstype: ext4
'''
    return (labs+f'              severity: {sev}\n'+'            exp_annotations:\n'+
            '              summary: '+json.dumps(annotation(name,'summary'))+'\n'+
            '              description: '+json.dumps(annotation(name,'description'))+'\n')

def case(name,size,avail,checks):
    txt='''  - name: {case}
    interval: 1m
    input_series:
      - series: 'node_filesystem_size_bytes{{job="disk-lab-nodes",lab_vm="ci-runner",mountpoint="/",fstype="ext4"}}'
        values: '{size}'
      - series: 'node_filesystem_avail_bytes{{job="disk-lab-nodes",lab_vm="ci-runner",mountpoint="/",fstype="ext4"}}'
        values: '{avail}'
    alert_rule_test:
'''.format(case=name,size=size,avail=avail)
    for tim,aname,severity,firing in checks:
        txt+=f'      - eval_time: {tim}\n        alertname: {aname}\n        exp_alerts:\n'
        txt+=expected(aname,severity) if firing else '          []\n'
    return txt

text='rule_files:\n  - /rules/disk-lab-alerts.yml\nevaluation_interval: 1m\ntests:\n'
text+=case('79-percent-no-warning','100+0x15','21+0x15', [('4m','DiskUsageWarning','warning',False)])
text+=case('81-percent-warning-after-2m','100+0x15','19+0x15', [('1m','DiskUsageWarning','warning',False),('4m','DiskUsageWarning','warning',True),('4m','DiskUsageCritical','critical',False)])
text+=case('95-percent-critical-after-1m','100+0x15','5+0x15', [('0m','DiskUsageCritical','critical',False),('4m','DiskUsageCritical','critical',True)])
text+=case('exactly-80-percent-warning','100+0x15','20+0x15',[('4m','DiskUsageWarning','warning',True),('4m','DiskUsageCritical','critical',False)])
text+=case('exactly-90-percent-critical','100+0x15','10+0x15',[('4m','DiskUsageCritical','critical',True)])
text+='''  - name: missing-exporter-metrics
    interval: 1m
    input_series: []
    alert_rule_test:
      - eval_time: 4m
        alertname: DiskUsageWarning
        exp_alerts: []
      - eval_time: 4m
        alertname: DiskUsageCritical
        exp_alerts: []
      - eval_time: 20m
        alertname: DiskFullPredicted24Hours
        exp_alerts: []
'''
text+=case('prediction-stable-positive','1000000+0x410','1000000+0x410', [('6h20m','DiskFullPredicted24Hours','warning',False)])
text+=case('prediction-steady-negative','1000000+0x410','1000000-1000x410', [('6h20m','DiskFullPredicted24Hours','warning',True)])
out.write_text(text)
print('Generated unit test fixture:',out)
