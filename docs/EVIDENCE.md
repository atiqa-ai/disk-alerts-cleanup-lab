# Acceptance evidence — 29 November 2026

Source: operator-shared terminal outputs and Mattermost screenshots from the actual three-machine lab. This repository does not contain live system logs, webhook secrets or snapshots of CI credentials.

## Monitoring and notification

| Source | Recorded observation |
|---|---|
| Host `check-live.py` | Prometheus/Alertmanager readiness passed; 4 targets UP; 3 rules inactive and healthy after tests |
| Prometheus historical `ALERTS` | VM2 warning `firing` from **15:58:00 to 15:58:45 UTC** (four samples) |
| Host `test-rule-file.sh` | Prometheus v3.13.5 image `promtool test rules` returned `SUCCESS` |
| Mattermost screenshot | VM2 warning FIRING, RESOLVED; 24h prediction FIRING, RESOLVED |
| Prediction state query | `DiskFullPredicted24Hours` `inactive`, `health: ok` after synthetic fill removed |
| Alertmanager counters | Slack-compatible total 24 attempts; client-error cumulative 6. These do not identify present failure; latest screenshot showed delivery |
| Recent Alertmanager error-filter check | No matching lines for specified filters after 15:00 UTC on review date; not an exhaustive audit |



## Visual Evidence

The following screenshots were captured from the project's Prometheus, GitHub Actions, and Mattermost interfaces during validation on 29 November 2026.

### EV-01 — Prometheus Monitoring Targets

![Prometheus Targets](https://github.com/user-attachments/assets/7ed4e279-0849-406a-8965-9ed979e85a3f)

**Result:** All four monitoring targets were UP: CI Runner, Nomad Client, Nomad, and Prometheus.

### EV-02 — Prometheus Alert Rule Health

![Prometheus Alert Rules](https://github.com/user-attachments/assets/bea77e0a-12f9-4bce-b627-c1f1365bf2bf)

**Result:** DiskUsageWarning, DiskUsageCritical, and DiskFullPredicted24Hours were loaded with OK health.

### EV-03 — GitHub Actions Workflow History

![GitHub Actions History](https://github.com/user-attachments/assets/08791866-cc38-47dd-b1f7-c1fbfae4aaee)

**Result:** Workflow history shows successful CI protection and Docker build runs.

### EV-04 — Real CI Guard Workflow

![Real CI Guard Test](https://github.com/user-attachments/assets/02532226-9744-434f-b5d4-51ba13403b73)

**Result:** Dedicated CI guard workflow #4 completed successfully. The VM1 terminal test separately confirmed that cleanup skipped while a real GitHub Actions worker was active.

### EV-05 — Successful Docker Build

![Successful Docker Build](https://github.com/user-attachments/assets/55f4c246-f2e7-4669-9f29-d501434728bc)

**Result:** The self-hosted GitHub Actions Docker build completed successfully.

### EV-06 — Mattermost Notifications

![Mattermost Disk Alerts](https://github.com/user-attachments/assets/bf81e0c2-7cdc-4a6b-b641-54e60492f5e3)

**Result:** Real disk-warning and 24-hour prediction alerts generated FIRING and RESOLVED notifications in Mattermost.

### EV-07 — Additional Lab Screenshot

![Lab Evidence](https://github.com/user-attachments/assets/72f2e4b1-77b0-412c-a673-a26a2a48572c)

**Result:** Additional project screenshot. Add a specific caption after confirming its contents.


## Monitoring and Notification

- **Host Health Check (`check-live.py`):** Prometheus and Alertmanager readiness passed; all 4 targets UP; all 3 alert rules inactive and healthy after testing.
- **Prometheus Alert History:** VM2 disk warning remained in the `firing` state from 15:58:00 to 15:58:45 UTC, with 4 recorded samples.
- **Alert Rule Testing (`test-rule-file.sh`):** Prometheus v3.13.5 `promtool test rules` returned `SUCCESS`.
- **Mattermost Notifications:** VM2 disk warning and 24-hour prediction alerts generated both `FIRING` and `RESOLVED` notifications.
- **Prediction Recovery:** `DiskFullPredicted24Hours` returned to `inactive` with `health: ok` after the synthetic disk-fill test.
- **Alertmanager Counters:** 24 Slack-compatible notification attempts and 6 cumulative client errors. Historical errors do not establish a current delivery failure; recent Mattermost messages were delivered successfully.
- **Recent Error Log Check:** No matching notification errors found after 15:00 UTC using the specified log filters. This was not an exhaustive audit.

## VM1 — CI Runner

- **Controlled Cleanup:** Available disk space increased from 11,101,628 KiB to 11,143,624 KiB, recovering **41,996 KiB (41.01 MiB)**.
- **Production Threshold Test:** A 6.11 GiB disposable file raised disk usage to 80%. The cleanup service executed successfully with exit code `0`, reclaiming 0 KiB.
- **Post-Test Recovery:** Root filesystem usage returned to 53% after removing the disposable test file.
- **Automatic Hourly Execution:** At 16:00:02 UTC, the cleanup service detected 53% disk usage against the 80% threshold and correctly skipped cleanup. Service result: `success`.
- **Real CI Workload Protection:** An active `Runner.Worker` was detected. Cleanup was safely skipped using a temporary 50% test threshold; production configuration remained unchanged.
- **GitHub Actions Verification:** Workflow run `46285627229` completed successfully.

## VM2 — Nomad Client

- **Simulated Allocation Protection:** Cleanup was skipped when a nonempty Nomad allocation directory was detected.
- **Running Container Protection:** Cleanup was skipped while an Alpine Docker container was running.
- **Real Nomad Workload Protection:** A real Nomad allocation and its `sleep-...` container were detected. Cleanup was skipped, and the running workload survived.
- **Production Threshold Test:** A 2.43 GiB disposable file raised disk usage to 80%. The cleanup service completed successfully with exit code `0`, reclaiming 0 KiB.
- **Post-Test Recovery:** Root filesystem usage returned to 61% after removing the disposable test file.
- **Automatic Hourly Execution:** At 16:00:05 UTC, the cleanup service detected 61% disk usage against the 80% threshold and correctly skipped cleanup. Service result: `success`.
- **Real Disk Warning:** Prometheus recorded 4 firing samples, while Mattermost received both `FIRING` and `RESOLVED` notifications.


Calculation
(11,143,624 - 11,101,628) KiB = 41,996 KiB.

41,996 / 1,024 = 41.01171875 MiB, reported as 41.01 MiB. This is measured free space gained during one VM1 test, not a guaranteed per-run saving.
<img width="1280" height="775" alt="Screenshot_2026-11-29_18-03-10" src="https://github.com/user-attachments/assets/72f2e4b1-77b0-412c-a673-a26a2a48572c" />
