# Disk Alerts and Automatic Cleanup for CI Runners and Servers

Local lab implementation of proactive root-disk monitoring, Mattermost notifications, and guarded, age-filtered cleanup for a GitHub Actions runner and a Nomad client.

## Problem and approach

Docker build artifacts, unused images and system journals can exhaust server storage and disrupt CI or scheduling. This project detects current pressure and extrapolated exhaustion, then runs a **separate hourly, workload-aware cleanup policy** on the affected VM. Alerts do **not** directly execute cleanup.

| Function | Implementation |
|---|---|
| Metrics | Node Exporter on two Ubuntu VMs; Prometheus on physical host |
| Warning | Root filesystem >= 80% for 2 minutes |
| Critical | Root filesystem >= 90% for 1 minute |
| Forecast | `predict_linear(available_bytes[6h], 24h) < 0` for 15 minutes |
| Notification | Prometheus → Alertmanager → Mattermost `#disk-alerts` (FIRING/RESOLVED) |
| Cleanup trigger | Hourly systemd timer; checks production `THRESHOLD=80` |
| Eligible data | Docker build cache/dangling images older than 168h; archived journals older than 7d |
| Workload guards | Skip for active GitHub Actions worker, running Docker containers or tracked Nomad allocations |

## Deployment topology

| Machine | Hostname | Role | Lab address |
|---|---|---|---|
| Physical Ubuntu host | `mavkaaa-R14P-Series` | Prometheus, Alertmanager, Nomad server, local Mattermost preview | Monitoring bound to `127.0.0.1` |
| VM 1 | `ci-runner-lab` | Docker and GitHub Actions self-hosted runner | `192.168.122.83` |
| VM 2 | `ubuntu-2` | Docker and Nomad client | `192.168.122.52` |

These are recorded lab identifiers; adapt addresses and host checks before use in another environment. This repository configures **an existing lab**. It does not provision Ubuntu VMs, the host monitoring stack, the GitHub runner, the Nomad cluster or Mattermost Server.

## Architecture

```mermaid
flowchart LR
    VM1[VM1 CI runner / Node Exporter] --> P[Host Prometheus]
    VM2[VM2 Nomad client / Node Exporter] --> P
    P -->|3 disk rules| A[Host Alertmanager]
    A -->|FIRING and RESOLVED| M[Mattermost disk-alerts]
    T1[VM1 systemd hourly timer] --> C1[Guarded cleanup: CI]
    T2[VM2 systemd hourly timer] --> C2[Guarded cleanup: Nomad]
```

**Alert path and cleanup path are independent.** See [Architecture](docs/ARCHITECTURE.md).

## Quick start: existing lab only

This package provides a role-specific one-command installer for the local cleanup component. **Review `docs/SETUP.md` before any deployment**; the installer backs up but replaces the VM's existing cleanup script, configuration, and systemd units.

```bash
# VM1 terminal (ci-runner-lab)
sudo bash scripts/setup.sh ci

# VM2 terminal (ubuntu-2)
sudo bash scripts/setup.sh nomad

# Physical host: inspect existing monitoring without changing services
bash scripts/host/verify-phase2.sh
```

Mattermost receiver setup is a separate, explicit operation requiring a private incoming webhook. Never commit the webhook or copy a secret file into this repository. Existing host configuration should be retained unless a change is necessary. See [Setup](docs/SETUP.md) and [Security](docs/SECURITY.md).

## Validation evidence — 29 Nov 2026

- All four monitoring targets UP; all three Prometheus rules healthy.
- Real 80% warning fired on VM1 and VM2; real 90% critical fired on VM1.
- Real VM2 warning and prediction FIRING/RESOLVED messages visible in Mattermost.
- Both VMs' installed services entered guarded cleanup at production 80%, exit 0.
- VM1 previously reclaimed **41,996 KiB (41.01 MiB)** in a controlled test; VM2 reclaimed **0 KiB** when no eligible data existed.
- Hourly systemd execution recorded at **16:00:02 UTC** (VM1) and **16:00:05 UTC** (VM2); both correctly skipped below threshold.
- A real running Nomad allocation on VM2 and a real GitHub Actions `Runner.Worker` on VM1 caused cleanup to skip; corresponding GitHub Actions run completed successfully.
- Prometheus rule test suite reported `SUCCESS`; local offline safety tests are included.

These are observations from operator-shared terminal outputs/screenshots, **not direct remote verification by this package**. See [Test matrix](docs/TESTING.md) and [Evidence](docs/EVIDENCE.md).

## Visual evidence

Three representative screenshots from the lab are shown below. For the full evidence set, including alert-rule health, Docker build history, timestamps, and test limitations, see [Acceptance evidence](docs/EVIDENCE.md).

### 1. Prometheus — infrastructure monitoring

![Prometheus Targets showing CI runner, Nomad client, Nomad and Prometheus UP](![Uploading promethous .png…](<img width="1821" height="992" alt="promethous " src="https://github.com/user-attachments/assets/dc60316f-503a-495b-bcab-938a1d5cfccf" />
)


*All four monitored targets were UP at the time of capture.*

### 2. Mattermost — real disk alerts and recovery

![Mattermost showing real VM2 disk usage and 24-hour prediction alerts firing and resolving](docs/evidence/mattermost-alerts.png)

*VM2 disk-warning and forecast alerts reached Mattermost with FIRING and RESOLVED notifications. This verifies delivery, not prediction accuracy.*

### 3. GitHub Actions — CI protection workflow

![Successful GitHub Actions real CI guard test workflow](<img width="1828" height="865" alt="GitHub Actions — Successful CI Pipeline" src="https://github.com/user-attachments/assets/27e0fedd-525e-447c-8629-a11dfe726d41" />
)

*The dedicated guard-test workflow succeeded. Separate VM1 terminal evidence confirmed that cleanup skipped while a real `Runner.Worker` was active.*

## Project files

| Path | Contents |
|---|---|
| `bin/` | Guarded cleanup implementation |
| `config/prometheus/` | Three disk alerts; host integration reference |
| `config/alertmanager/` | Receiver template with external secret file |
| `config/cleanup/`, `config/systemd/` | VM role policies and hourly timer |
| `scripts/vm/`, `scripts/host/` | Install, inspect, back up and roll back |
| `acceptance/` | Manual end-to-end acceptance tools; some change lab disk state |
| `tests/` | Mock-based non-destructive tests |
| `.github/workflows/` | Docker build, live CI guard, repository checks |
| `docs/` | Architecture, requirements, setup, operations, safety and evidence |

## Operational limitations

This is a **lab-scale safety mechanism**, not a production-safe garbage collector. Cleanup may reclaim **zero** bytes. Active-workload checks are conservative but not atomic with pruning. Forecasting is linear extrapolation, **not** a reliable guarantee of 24-hour advance notice; rapid disk-filling tests caused transient forecast alerts. The self-hosted runner must only execute trusted workflows. The bundled Dockerfile is a **minimal CI build fixture**, not a recovered copy of the original repository Dockerfile.

For deployment, troubleshooting, rollback and GitHub publishing, see [Setup](docs/SETUP.md), [Runbook](docs/RUNBOOK.md) and [Publishing](docs/PUBLISHING.md).
