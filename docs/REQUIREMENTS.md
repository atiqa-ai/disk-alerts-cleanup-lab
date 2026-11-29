# Requirements and acceptance criteria

## Functional requirements

| ID | Requirement | Acceptance evidence |
|---|---|---|
| FR-01 | Monitor root disk on CI runner and Nomad client | Two `disk-lab-nodes` targets UP |
| FR-02 | Warn when root disk usage reaches 80% | `DiskUsageWarning` fires after 2m |
| FR-03 | Mark disk usage >=90% critical | `DiskUsageCritical` fires after 1m |
| FR-04 | Forecast exhaustion within 24h from six hours of samples | `predict_linear` rule evaluates; firing and resolution tested |
| FR-05 | Deliver FIRING and RESOLVED notifications to Mattermost | Actual messages visible in `#disk-alerts` |
| FR-06 | Check VM disk usage every hour | Enabled, active timer and successful service logs |
| FR-07 | Clean only eligible unused Docker cache/images and archived journals above threshold | Command allowlist; measured output |
| FR-08 | Protect active CI execution | Real `Runner.Worker` causes safe skip |
| FR-09 | Protect active Nomad workload | Real running allocation/container causes safe skip |
| FR-10 | Preserve workloads/volumes and enable rollback | No volume/alloc deletion commands; backed-up config/units |
| FR-11 | Provide reproducible lab deployment and operator runbook | Role-specific setup, health verification and rollback documented |
| FR-12 | Supply implementation and validation artifacts in a GitHub repository | Configs, scripts, tests, evidence and PR-ready tree |

## Non-functional requirements

- **Safety:** default behavior on unknown workload state is to skip; no direct volume, container, network, runner workspace or Nomad allocation deletion.
- **Least disruption:** no VM reprovisioning or Nomad/runner restart during normal setup; stop and reload only the cleanup timer when changing its own units.
- **Auditability:** systemd journal, Prometheus state and Mattermost posts provide observable outcomes.
- **Security:** webhook stored in root-controlled file; no credentials in Git.
- **Scope:** single-machine host and two local VMs; offline/local-first after dependencies are available; no enterprise high availability guarantee.
- **Recovery:** eligible Docker data/journals may be reclaimed, but amount is not guaranteed; thresholds are measurements, not guarantees.

## Explicitly out of scope

- Automatically changing VM disk size or cleaning arbitrary filesystem paths.
- Deleting Docker volumes, containers or Nomad allocation directories.
- Synchronously invoking cleanup from Alertmanager webhooks.
- High-availability production deployment, multi-node HA testing or guaranteed 24-hour early notice.
- Recreating the existing host monitoring environment, Nomad cluster, CI runner installation or Mattermost preview server.

See [Testing](TESTING.md) for the observed acceptance status.
