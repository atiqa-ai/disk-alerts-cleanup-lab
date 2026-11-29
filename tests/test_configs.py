#!/usr/bin/env python3
"""Static assertions for expected labels and non-destructive policy."""
from pathlib import Path
import re
import unittest

ROOT = Path(__file__).resolve().parents[1]

class ProjectFileTests(unittest.TestCase):
    def test_all_required_files_exist(self):
        for p in [
            'config/prometheus/disk-lab-alerts.yml',
            'config/alertmanager/mattermost.yml',
            'config/alertmanager/pending.yml',
            'config/systemd/disk-lab-cleanup.service',
            'config/systemd/disk-lab-cleanup.timer',
            'config/cleanup/ci-runner.conf',
            'config/cleanup/nomad-client.conf',
            'bin/disk-lab-cleanup',
            'scripts/host/send-test-alert.sh',
            'scripts/vm/install.sh',
        ]:
            self.assertTrue((ROOT / p).is_file(), p)

    def test_alertnames(self):
        s=(ROOT / 'config/prometheus/disk-lab-alerts.yml').read_text()
        for name in ('DiskUsageWarning','DiskUsageCritical','DiskFullPredicted24Hours'):
            self.assertIn(f'- alert: {name}',s)
        self.assertIn('predict_linear(', s)
        self.assertIn('job="disk-lab-nodes"',s)

    def test_webhook_not_hardcoded(self):
        s=(ROOT / 'config/alertmanager/mattermost.yml').read_text()
        self.assertIn('api_url_file: /etc/prometheus/secrets/mattermost-webhook-url',s)
        self.assertNotIn('api_url: http',s)
        self.assertIn('job="disk-lab-nodes"',s)

    def test_no_dangerous_docker_commands(self):
        s=(ROOT / 'bin/disk-lab-cleanup').read_text()
        self.assertIn('docker builder prune --force --filter "until=$RETENTION"',s)
        self.assertIn('docker image prune --force --filter "until=$RETENTION"',s)
        for dangerous in ('docker system prune','docker volume prune','docker image prune -a','rm -rf /opt/nomad'):
            self.assertNotIn(dangerous,s)

    def test_timers_hourly(self):
        s=(ROOT / 'config/systemd/disk-lab-cleanup.timer').read_text()
        self.assertIn('OnCalendar=hourly',s)
        self.assertIn('Persistent=true',s)

if __name__=='__main__':
    unittest.main(verbosity=2)
