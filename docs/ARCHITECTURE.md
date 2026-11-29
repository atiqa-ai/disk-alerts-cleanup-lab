# Architecture and execution flow

## Nodes and responsibilities

```mermaid
flowchart TB
 subgraph LAB[Ubuntu/libvirt lab]
    subgraph H[Physical host]
       P[Prometheus / existing Nomad monitoring job]
       A[Alertmanager / systemd]
       M[Mattermost preview / local Docker]
    end
    subgraph C[VM1: ci-runner-lab]
       E1[Node Exporter :9100]
       G[GitHub Actions Runner]
       D1[Docker engine]
       U1[Hourly systemd timer] --> X1[Role: ci cleanup]
       X1 --> D1
    end
    subgraph N[VM2: ubuntu-2]
       E2[Node Exporter :9100]
       NC[Nomad client]
       D2[Docker engine]
       U2[Hourly systemd timer] --> X2[Role: nomad cleanup]
       X2 --> D2
    end
    E1 --> P
    E2 --> P
    P -->|3 disk alerts| A
    A -->|Slack-compatible webhook| M
 end
```

### Monitoring path

1. Prometheus scrapes root ext4 filesystem metrics from Node Exporter.
2. Rules evaluate 80% warning (`for: 2m`), 90% critical (`for: 1m`) and 24h predicted exhaustion (`for: 15m`).
3. Prometheus sends firing/resolved alerts to Alertmanager.
4. Alertmanager groups by `alertname` and `lab_vm`, then posts through the Mattermost incoming-webhook secret.

### Cleanup path

1. systemd schedules `disk-lab-cleanup.service` hourly on each VM.
2. Script loads `/etc/disk-lab/cleanup.conf`, obtains an execution lock and reads root filesystem use.
3. If below `80%`, exit without deleting data.
4. At threshold, verify Docker is responsive; on VM1 reject active `Runner.Worker`; on VM2 reject inactive Nomad, any running container or any allocation directory entry.
5. When idle, allow `docker builder prune --filter until=168h`, dangling `docker image prune --filter until=168h` and archived journal vacuum `--vacuum-time=7d`.
6. Log before/after available KiB, retaining the service audit trail.

**There is no Alertmanager → cleanup execution edge.** The hourly cleanup policy runs locally and independently of notification delivery.

## Security boundaries

- Alertmanager webhook material resides on the physical host under `/etc/prometheus/secrets/`; Git contains only its file path.
- Root executes cleanup through the installed systemd service; `DISK_LAB_CONFIG` is only for controlled trusted tests.
- Nomad and GitHub runner credentials are not required for the cleanup code.
- Docker and Nomad workload guards are **not transactional**: work can start after the idle check and before pruning. This design is lab-only until coordination/locking is improved.

## Data retained / deleted

| Eligible for deletion when above threshold and idle | Never targeted by cleanup |
|---|---|
| Old unused Docker build cache | Docker volumes, networks or containers |
| Old dangling Docker images | Runner `_work` and job artifacts |
| Archived journal data outside 7d retention | Nomad allocations and `/opt/nomad/data` |

## Forecast behavior

`predict_linear(node_filesystem_avail_bytes[6h], 24*3600) < 0` fits a straight line through available-space samples. Sudden synthetic disk filling can produce a false-positive forecast. **Do not interpret a negative predicted value as physical negative space or as a guarantee of one-day warning.**
