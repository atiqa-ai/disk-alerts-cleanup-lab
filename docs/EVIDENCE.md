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


Monitoring and notification
Source	Recorded observation
Host check-live.py	Prometheus/Alertmanager readiness passed; 4 targets UP; 3 rules inactive and healthy after tests
Prometheus historical ALERTS	VM2 warning firing from 15:58:00 to 15:58:45 UTC (four samples)
Host test-rule-file.sh	Prometheus v3.13.5 image promtool test rules returned SUCCESS
Mattermost screenshot	VM2 warning FIRING, RESOLVED; 24h prediction FIRING, RESOLVED
Prediction state query	DiskFullPredicted24Hours inactive, health: ok after synthetic fill removed
Alertmanager counters	Slack-compatible total 24 attempts; client-error cumulative 6. These do not identify present failure; latest screenshot showed delivery
Recent Alertmanager error-filter check	No matching lines for specified filters after 15:00 UTC on review date; not an exhaustive audit


VM1: CI runner
Event	Observed result
Controlled cleanup with temporary lower threshold	available space 11,101,628 → 11,143,624 KiB, gain 41,996 KiB
Production 80% threshold	6.11 GiB disposable file; service entered cleanup at 80%, exit 0, reclaimed 0 KiB
Post-test root disk	usage fell to 53% after disposable file deletion
Automatic hourly execution	16:00:02 UTC, role ci, disk 53%, threshold 80%, skipped, service result success
Real GitHub Actions protection	Runner.Worker present; temporary test threshold 50%; cleanup skipped; config unchanged
Corresponding GitHub workflow	successful run 46285627229


VM2: Nomad client
Event	Observed result
Simulated allocation guard	Nonempty allocation directory caused skip
Running container guard	Alpine container caused skip
Real Nomad allocation guard	Allocation and sleep-... container detected; cleanup skipped; job survived
Production 80% threshold	2.43 GiB disposable file; cleanup service exit 0; reclaimed 0 KiB
Post-test root disk	returned to 61% after disposable file deletion
Automatic hourly execution	16:00:05 UTC, role nomad, 61%, threshold 80%, skipped, service result success
Real VM2 warning	4 Prometheus firing samples and Mattermost FIRING/RESOLVED


Calculation
(11,143,624 - 11,101,628) KiB = 41,996 KiB.

41,996 / 1,024 = 41.01171875 MiB, reported as 41.01 MiB. This is measured free space gained during one VM1 test, not a guaranteed per-run saving.
<img width="1280" height="775" alt="Screenshot_2026-11-29_18-03-10" src="https://github.com/user-attachments/assets/72f2e4b1-77b0-412c-a673-a26a2a48572c" />
