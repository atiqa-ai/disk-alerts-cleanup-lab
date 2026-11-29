# Pre-publication release checklist

- [ ] Confirm canonical VM cleanup script matches the tested installed script or record intentional differences.
- [ ] Review reference Alertmanager routing so unrelated Nomad/monitoring alerts are not dropped.
- [ ] Retain the original tested Dockerfile if it differs from the included minimal fixture.
- [ ] Run repository offline tests and Bash syntax checks.
- [ ] Verify correct hostnames, disk retention values, timers and local addresses in documentation.
- [ ] Confirm no secrets, service credentials, webhook tokens, runner credentials or VM data are tracked.
- [ ] Inspect Git diff and review the PR for unintended overwrites.
- [ ] Confirm GitHub Actions repository-checks workflow succeeds.
- [ ] Attach sanitized test evidence to the PR and retain operator backups outside Git.
- [ ] Record known limitations: no guaranteed 24h prediction, no guaranteed positive reclaim, concurrency race.
