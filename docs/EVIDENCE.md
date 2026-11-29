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

![Cropped Mattermost alert evidence](evidence/mattermost-alerts.png)

*The evidence image is cropped from the user-supplied Mattermost screenshot to show alert content without the browser toolbar. The screenshot verifies delivery and resolution, not prediction quality.*

## VM1: CI runner

| Event | Observed result |
|---|---|
| Controlled cleanup with temporary lower threshold | available space **11,101,628 → 11,143,624 KiB**, gain **41,996 KiB** |
| Production 80% threshold | 6.11 GiB disposable file; service entered cleanup at 80%, exit 0, reclaimed 0 KiB |
| Post-test root disk | usage fell to 53% after disposable file deletion |
| Automatic hourly execution | 16:00:02 UTC, role `ci`, disk 53%, threshold 80%, skipped, service result success |
| Real GitHub Actions protection | `Runner.Worker` present; temporary test threshold 50%; cleanup skipped; config unchanged |
| Corresponding GitHub workflow | [successful run 46285627229](https://github.com/atiqa-ai/disk-alerts-cleanup-lab/actions/runs/46285627229) |

## VM2: Nomad client

| Event | Observed result |
|---|---|
| Simulated allocation guard | Nonempty allocation directory caused skip |
| Running container guard | Alpine container caused skip |
| Real Nomad allocation guard | Allocation and `sleep-...` container detected; cleanup skipped; job survived |
| Production 80% threshold | 2.43 GiB disposable file; cleanup service exit 0; reclaimed 0 KiB |
| Post-test root disk | returned to 61% after disposable file deletion |
| Automatic hourly execution | 16:00:05 UTC, role `nomad`, 61%, threshold 80%, skipped, service result success |
| Real VM2 warning | 4 Prometheus firing samples and Mattermost FIRING/RESOLVED |

### Calculation

`(11,143,624 - 11,101,628) KiB = 41,996 KiB`.

`41,996 / 1,024 = 41.01171875 MiB`, reported as **41.01 MiB**. This is measured free space gained during one VM1 test, not a guaranteed per-run saving.

## Gaps and disclosure

- The provided source package cannot guarantee accurate 24-hour advance prediction under all disk-consumption patterns; sudden lab writes can distort the regression.
- Neither production 80% test recovered eligible aged cache in that run; the apparent usage reset came from removing disposable test files.
- The last live CI guard output and GitHub success were operator-shared, not directly executed here.
- Exporter-down notification and deliberate webhook-failure recovery were not demonstrated; these are beyond the three original alert types.
- Installed host Alertmanager unit name and final VM1/VM2 script checksums have not been re-read directly from the machines during this repository assembly.
