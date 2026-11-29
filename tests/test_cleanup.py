#!/usr/bin/env python3
"""Offline tests with mocked Docker/df/journalctl. No real pruning is performed."""
import os
import pathlib
import subprocess
import tempfile
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]
SCRIPT = ROOT / 'bin' / 'disk-lab-cleanup'

MOCK = r'''#!/usr/bin/env bash
set -e
printf '%s %s\n' "$0" "$*" >> "$DISK_LAB_TEST_CALLS"
case "${0##*/}" in
  df)
    if [[ "$1" == '-Pk' ]]; then
      printf 'Filesystem 1024-blocks Used Available Capacity Mounted on\n/dev/mock 1000 850 150 85%% /\n'
    else
      printf 'Filesystem 1024-blocks Used Available Capacity Mounted on\n/dev/mock 1000 850 150 %s%% /\n' "${SIM_USAGE:-85}"
    fi ;;
  docker)
    if [[ "${1:-}" == 'ps' && "${SIM_CONTAINERS:-0}" == '1' ]]; then echo abcdef123456; fi
    if [[ "${1:-}" == 'system' ]]; then echo 'Mock Docker storage'; fi ;;
  journalctl)
    if [[ "${1:-}" == '--disk-usage' ]]; then echo 'Mock journal usage'; fi ;;
  pgrep)
    if [[ "${SIM_WORKER:-0}" == '1' ]]; then exit 0; else exit 1; fi ;;
  systemctl)
    if [[ "${SIM_NOMAD_ACTIVE:-1}" == '1' ]]; then echo active; else echo inactive; fi ;;
  find)
    if [[ "${SIM_ALLOC_EXISTS:-0}" == '1' ]]; then echo /opt/nomad/data/alloc/mock; fi ;;
esac
'''

class CleanupSafetyTests(unittest.TestCase):
    def run_case(self, role='ci', usage='85', mode='--apply', worker='0', containers='0', nomad='1', allocations='0'):
        with tempfile.TemporaryDirectory() as d:
            wd = pathlib.Path(d)
            cfg = wd / 'cleanup.conf'
            cfg.write_text(f'ROLE={role}\nTHRESHOLD=80\nRETENTION=168h\nJOURNAL_KEEP=7d\n')
            calls = wd / 'calls.log'
            mockbin = wd / 'mockbin'
            mockbin.mkdir()
            for name in ['df', 'docker', 'journalctl', 'pgrep', 'systemctl', 'find']:
                cmd = mockbin / name
                cmd.write_text(MOCK)
                cmd.chmod(0o755)
            env = os.environ.copy()
            env.update({
                'PATH': f'{mockbin}:{env["PATH"]}',
                'DISK_LAB_CONFIG': str(cfg),
                'DISK_LAB_TEST_CALLS': str(calls),
                'SIM_USAGE': usage,
                'SIM_WORKER': worker,
                'SIM_CONTAINERS': containers,
                'SIM_NOMAD_ACTIVE': nomad,
                'SIM_ALLOC_EXISTS': allocations,
                'DISK_LAB_TEST_ALLOC_DIR': str(wd),
            })
            result = subprocess.run(['bash', str(SCRIPT), mode], env=env, text=True, capture_output=True)
            log = calls.read_text() if calls.exists() else ''
            return result, log

    def test_dry_run_never_prunes(self):
        result, log = self.run_case(mode='--dry-run')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('DRY RUN', result.stdout)
        self.assertNotIn('prune', log)
        self.assertNotIn('vacuum', log)

    @unittest.skipUnless(os.geteuid() == 0, 'Apply-mode tests require root for the script safety check')
    def test_below_threshold_never_prunes(self):
        result, log = self.run_case(usage='53')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('Below threshold', result.stdout)
        self.assertNotIn('prune', log)
        self.assertNotIn('vacuum', log)

    @unittest.skipUnless(os.geteuid() == 0, 'Apply-mode tests require root')
    def test_ci_runner_worker_blocks_cleanup(self):
        result, log = self.run_case(worker='1')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('Active GitHub Actions worker', result.stdout)
        self.assertNotIn('prune', log)

    @unittest.skipUnless(os.geteuid() == 0, 'Apply-mode tests require root')
    def test_running_container_blocks_ci_cleanup(self):
        result, log = self.run_case(containers='1')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('Running Docker', result.stdout)
        self.assertNotIn('prune', log)

    @unittest.skipUnless(os.geteuid() == 0, 'Apply-mode tests require root')
    def test_inactive_nomad_blocks_cleanup(self):
        result, log = self.run_case(role='nomad', nomad='0')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('Nomad service is not active', result.stdout)
        self.assertNotIn('prune', log)

    @unittest.skipUnless(os.geteuid() == 0, 'Apply-mode tests require root')
    def test_nomad_running_container_blocks_cleanup(self):
        result, log = self.run_case(role='nomad', containers='1')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('Running Docker', result.stdout)
        self.assertNotIn('prune', log)

    @unittest.skipUnless(os.geteuid() == 0, 'Apply-mode tests require root')
    def test_idle_ci_only_approved_prune_commands(self):
        result, log = self.run_case()
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('builder prune --force --filter until=168h', log)
        self.assertIn('image prune --force --filter until=168h', log)
        self.assertIn('journalctl --vacuum-time=7d', log)
        self.assertNotIn('volume prune', log)
        self.assertNotIn('system prune', log)
        self.assertNotIn('image prune -a', log)
        self.assertNotIn('nomad', log.lower())

    @unittest.skipUnless(os.geteuid() == 0, 'Apply-mode tests require root')
    def test_idle_nomad_only_approved_prune_commands(self):
        result, log = self.run_case(role='nomad')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('builder prune --force --filter until=168h', log)
        self.assertIn('image prune --force --filter until=168h', log)
        self.assertIn('journalctl --vacuum-time=7d', log)

    @unittest.skipUnless(os.geteuid() == 0, 'Apply-mode tests require root')
    def test_nomad_allocation_directory_blocks_cleanup(self):
        result, log = self.run_case(role='nomad', allocations='1')
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn('Nomad allocation directory not empty', result.stdout)
        self.assertNotIn('prune', log)

    def test_invalid_role_fails(self):
        result, log = self.run_case(role='host', mode='--dry-run')
        self.assertNotEqual(result.returncode, 0)
        self.assertNotIn('prune', log)

if __name__ == '__main__':
    unittest.main(verbosity=2)
