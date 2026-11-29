# Operations and incident runbook

## Daily health check

**Physical host:**

```bash
python3 acceptance/host/check-live.py
curl -fsS http://127.0.0.1:9093/-/ready
```

**VM1 / VM2:**

```bash
df -h /
grep -E '^(ROLE|THRESHOLD|RETENTION|JOURNAL_KEEP)=' /etc/disk-lab/cleanup.conf
systemctl is-active disk-lab-cleanup.timer
systemctl is-enabled disk-lab-cleanup.timer
systemctl list-timers --all disk-lab-cleanup.timer
sudo journalctl -u disk-lab-cleanup.service -n 50 --no-pager
sudo /usr/local/sbin/disk-lab-cleanup --dry-run
```

## Alert triage

| Signal | Operator action |
|---|---|
| `DiskUsageWarning` firing | Check `df -h /`, Docker reclaimable storage and running CI/Nomad workload. |
| `DiskUsageCritical` firing | Confirm remaining GiB; avoid risky live deletion. If necessary pause lab workload and use reviewed retention-aware cleanup. |
| `DiskFullPredicted24Hours` firing | Inspect recent disk-growth trend and available bytes. Abrupt test writes may cause false-positive regression. |
| Alert RESOLVED | Confirm disk usage below threshold and host metrics current; don't infer recovered bytes from alert resolution alone. |
| No alert received | Check scrape target, rule state, Prometheus → Alertmanager and Mattermost webhook routing in that order. |

## Cleanup decision tree

1. If disk usage is below 80%, scheduled service exits without pruning.
2. If an active CI worker, Docker container, Nomad job allocation or uncertain Nomad state is detected, defer cleanup and report the guard message.
3. If above threshold and idle, the service prunes only eligible cache, dangling images and archived journals; record KiB before/after.
4. If reclaimed space is `0 KiB`, this is a valid outcome when no eligible data exists. **Never switch to volume or allocation deletion** to force a nonzero result.

To inspect service result:

```bash
systemctl show disk-lab-cleanup.service -p Result -p ExecMainStatus -p ExecMainStartTimestamp
```

To request an **explicit** cleanup (review workload state first):

```bash
sudo systemctl start disk-lab-cleanup.service
```

This follows the production threshold and may delete eligible unused cache. Use `--dry-run` for a non-destructive inspection first.

## Disable or roll back

On the affected VM:

```bash
sudo systemctl disable --now disk-lab-cleanup.timer
```

For installed files, recover the exact backup path printed by the installer:

```bash
sudo bash scripts/vm/rollback.sh /var/backups/disk-lab/<ACTUAL-BACKUP-DIRECTORY>
```

This restores cleanup config and units, **not** cache/images/journals already pruned.

Alertmanager rollback on the physical host (only if its original helper was used):

```bash
sudo bash scripts/host/rollback-alertmanager.sh /var/backups/disk-lab/<ACTUAL-ALERTMANAGER-BACKUP>
```

## Troubleshooting

- **VM1 CI guard:** check `pgrep -af 'Runner.Worker'`, `docker ps`, GitHub runner service and job status. A finished job cannot prove live guard behavior.
- **VM2 Nomad guard:** check `systemctl is-active nomad`, `docker ps`, `sudo find /opt/nomad/data/alloc -mindepth 1 -maxdepth 1 -printf '%f\n'`. Nomad may retain directories until its own garbage collection; do not delete them manually.
- **Timer appears idle:** an `OnCalendar=hourly` timer runs once each hour; check last trigger and journal entries rather than assuming `inactive` oneshot service is an error.
- **Notification missing:** inspect Alertmanager route matching and cumulative notification counters; a cumulative failure total alone does not prove a current outage. Do not print webhook secret.
- **Forecast spike:** use raw `node_filesystem_avail_bytes` and recent writes to assess whether the 6h trend represents ongoing consumption.

## Post-incident record

Capture timestamp (UTC), hostname, usage %, alert state, Mattermost delivery, protection decision, before/after available KiB, service exit status, and whether a manual test file was removed. Use `docs/EVIDENCE.md` format; never include webhook URLs, passwords, runner credentials or private job payloads.
