# Security and safety boundaries

## Secrets

- Never commit the incoming webhook URL, runner `.credentials`, `.runner`, Nomad tokens, SSH keys, local VM disk images, database state or backups.
- Mattermost secret belongs at `/etc/prometheus/secrets/mattermost-webhook-url` with restricted permissions and a suitable Alertmanager service group.
- The repository stores **only** a reference path; the webhook itself is not recoverable from this ZIP.
- If a secret leaks, rotate it in Mattermost and update the installed private file. Do not rely only on deleting a Git commit.

## Workload protection

- Root script executes on a **lab VM** only. VM installer validates expected hostname and Docker/Nomad service state.
- Protected: Docker volumes, containers, networks, GitHub runner `_work`, Nomad allocation data and unrelated directories.
- Root cleanup holds an advisory lock to avoid overlapping instances.
- CI worker and Nomad allocation checks can race with new jobs; this mechanism is **not safe for unattended production** without coordinated job scheduling/locking.
- An environment-provided `DISK_LAB_CONFIG` is intended for **trusted, root-invoked test use**, not untrusted user input.
- A failed or uncertain safety check should cause the operator to stop and inspect rather than broaden deletion.

## Public GitHub considerations

A self-hosted Actions runner may execute code from repository workflows. Limit who can edit/trigger workflows, review fork permissions, and avoid exposing a privileged runner to untrusted contributions. Keep the build and guard workflows manually dispatched. The separate repository-check workflow uses GitHub-hosted infrastructure.

## Reporting

Do not publish unredacted browser address bars with embedded tokens, authentication prompt contents, local secret files, SSH keys, host identifiers unrelated to the lab or full system diagnostics. Evidence provided here is deliberately limited to test outcomes.
