# Installation and reproducibility

**Scope:** reuse the existing physical Ubuntu host, CI VM and Nomad VM. **Do not run the VM installer on the physical host.** Place this repository at `~/projects/disk-alerts-cleanup-lab` on the physical host and copy it to `~/disk-alerts-cleanup-lab` on each VM, or clone it independently. SSH examples assume the previously verified lab IP addresses.

## Prerequisites

| Physical host | VM1 | VM2 |
|---|---|---|
| Working Prometheus `127.0.0.1:9090`, Alertmanager `127.0.0.1:9093`, Nomad monitoring | Docker, Node Exporter, GitHub Actions runner, systemd | Docker, Node Exporter, Nomad client, systemd |
| Existing Prometheus scrape jobs and rule path | Root/sudo access | Root/sudo access |
| Mattermost `disk-alerts` incoming webhook | Expected hostname `ci-runner-lab` | Expected hostname `ubuntu-2` |

The local Mattermost preview at `127.0.0.1:8065` was already running during acceptance. This repository does **not** recreate its database, Docker Compose settings or server. Existing host Prometheus scraping must be preserved.

## Transfer from physical host (optional)

```bash
# Run in physical-host terminal from the directory that contains this repository:
scp -r disk-alerts-cleanup-lab manoo@192.168.122.83:~/
scp -r disk-alerts-cleanup-lab nomad-client-lab@192.168.122.52:~/
```

## VM 1 — installation

```bash
# Run on manoo@ci-runner-lab
cd ~/disk-alerts-cleanup-lab
hostname -s
sudo bash scripts/setup.sh ci
```

## VM 2 — installation

```bash
# Run on nomad-client-lab@ubuntu-2
cd ~/disk-alerts-cleanup-lab
hostname -s
sudo bash scripts/setup.sh nomad
```

The role-specific wrapper executes `scripts/vm/install.sh`, which validates host identity/services, backs up previous cleanup files under `/var/backups/disk-lab/`, installs the root-owned cleanup command/config/systemd units, enables the timer and runs `scripts/vm/verify.sh`. **Do not run this on already-working VMs simply to publish to GitHub.** The installer can replace the installed cleanup files; inspect/diff before changing a validated environment.

## Physical host — monitoring configuration

Existing Prometheus on Nomad and Alertmanager are operational. Verify without modifying:

```bash
cd ~/projects/disk-alerts-cleanup-lab
bash scripts/host/verify-phase2.sh
python3 acceptance/host/check-live.py
```

Three rules are in `config/prometheus/disk-lab-alerts.yml`. The `nomad-integration.reference.yml` snippet shows the required rule path and Alertmanager target; it is **not a complete `prometheus.yml`** and must not replace the existing scrape configuration.

### Alertmanager and Mattermost

If Mattermost delivery already works, **keep the installed Alertmanager config unchanged**. `config/alertmanager/mattermost.yml` is a lab-only reference whose default receiver drops unrelated alerts; it needs operator review before use where other alerts exist.

For a new matching lab, create a Mattermost incoming webhook targeting `#disk-alerts`. On the physical host, verify the installed Alertmanager systemd unit name and config path (`systemctl list-unit-files '*alertmanager*'`). The original helper assumes the `prometheus-alertmanager` unit and `/etc/prometheus/alertmanager.yml`:

```bash
# Only if these paths/service actually match the host, and configuration is required:
sudo bash scripts/host/configure-mattermost.sh --allow-http-lab
```

Use `--allow-http-lab` **only** for the existing isolated HTTP preview. For HTTPS omit that option. The helper requests the webhook interactively; never paste it into tracked files or logs. Check an Alertmanager backup is recorded before reloading.

## Offline and live tests

```bash
# Any Linux checkout: no live Docker deletion
sudo python3 -m unittest discover -s tests -p 'test_*.py' -v
for f in bin/disk-lab-cleanup scripts/*.sh scripts/vm/*.sh scripts/host/*.sh; do bash -n "$f"; done

# On host, existing Prometheus image required locally
bash acceptance/host/test-rule-file.sh
```

The **manual acceptance scripts under `acceptance/` are not installation steps**. Production threshold scripts temporarily fill a lab disk and can invoke actual pruning. Read [Testing](TESTING.md) and require a dedicated lab maintenance window before running them.

## One-command scope

`sudo bash scripts/setup.sh ci|nomad` makes the **cleanup component** reproducible on an existing VM. A single command that fully provisions all three machines from bare Ubuntu was not part of the verified source package; claiming such a workflow would be misleading.
