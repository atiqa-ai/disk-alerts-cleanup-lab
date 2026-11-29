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


These images originate from the project's observed Prometheus and GitHub Actions interfaces. 
Evidence image	What it directly demonstrates

[01-prometheus-targets.png](<img width="1821" height="992" alt="promethous " src="https://github.com/user-attachments/assets/7ed4e279-0849-406a-8965-9ed979e85a3f" />
)	
[02-prometheus-rule-health.png](<img width="1821" height="992" alt="prometheus rul health" src="https://github.com/user-attachments/assets/bea77e0a-12f9-4bce-b627-c1f1365bf2bf" />
)
	DiskUsageWarning, DiskUsageCritical, and DiskFullPredicted24Hours rules displayed with OK health
[03-github-actions-workflow-history.png](<img width="1828" height="865" alt="gihub actions run flow" src="https://github.com/user-attachments/assets/08791866-cc38-47dd-b1f7-c1fbfae4aaee" />
)	GitHub Actions run history with successful guard tests and Docker build run
[04-github-actions-ci-guard-success.png](<img width="1828" height="865" alt="GitHub Actions — Successful CI Pipeline" src="https://github.com/user-attachments/assets/02532226-9744-434f-b5d4-51ba13403b73" />
)	Dedicated GitHub Actions real CI guard test #4 completed successfully
[05-github-actions-docker-build-success.png](<img width="1821" height="992" alt="successful docker build" src="https://github.com/user-attachments/assets/55f4c246-f2e7-4669-9f29-d501434728bc" />
)	Self-hosted CI Docker build #2 completed successfully; one Node.js 20 deprecation warning is visible
[mattermost-alerts.png](<img width="1821" height="992" alt="Mattermost " src="https://github.com/user-attachments/assets/bf81e0c2-7cdc-4a6b-b641-54e60492f5e3" />
)
	Real VM2 disk warning and forecast alert delivery/resolution in Mattermost


EV-01 — Prometheus targets

Captured state: disk-lab-nodes 2/2 UP, nomad 1/1 UP, prometheus 1/1 UP.
EV-02 — Alert-rule health

The three alert rules are loaded and evaluated with OK health. This screenshot does not by itself prove past firing.
EV-03 — GitHub Actions workflow history

Overview includes successful CI guard and Docker build runs; this is evidence of run history, not proof that every cleanup guard fired.
EV-04 — GitHub Actions real CI guard job

The guard-test workflow completed successfully. The accompanying VM1 terminal test separately showed Active GitHub Actions worker found. Cleanup skipped. and production configuration unchanged.
EV-05 — GitHub Actions Docker build

The docker-build job is successful. The visible Node.js 20 deprecation warning is non-blocking for this run.
EV-06 — Mattermost alert notifications

Captured notifications include VM2 DiskUsageWarning and DiskFullPredicted24Hours firing and resolved messages. This proves delivered alerts, not 24-hour prediction accuracy.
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
