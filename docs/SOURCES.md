# Primary technical references

These are vendor manuals used to validate the design terms and configuration semantics. Lab test outcomes are documented separately in [Evidence](EVIDENCE.md).

1. [Prometheus alerting rules](https://prometheus.io/docs/prometheus/latest/configuration/alerting_rules/) — alert expressions, `for` and annotations.
2. [Prometheus PromQL `predict_linear`](https://prometheus.io/docs/prometheus/3.13/querying/functions/#predict_linear) — linear-regression extrapolation.
3. [Prometheus rule unit tests](https://prometheus.io/docs/prometheus/latest/configuration/unit_testing_rules/) — `promtool test rules` fixture format.
4. [Alertmanager configuration](https://prometheus.io/docs/alerting/latest/configuration/) — receivers, Slack-compatible config and resolved notifications.
5. [Docker builder prune](https://docs.docker.com/reference/cli/docker/builder/prune/) — eligible build-cache pruning.
6. [Docker image prune](https://docs.docker.com/reference/cli/docker/image/prune/) — dangling-image default and age filters.
7. [Nomad constraint job specification](https://developer.hashicorp.com/nomad/docs/job-specification/constraint) — place test workload on a chosen client.
8. [systemd.timer manual](https://www.freedesktop.org/software/systemd/man/latest/systemd.timer.html) — `OnCalendar` and `Persistent`.
9. [GitHub Actions self-hosted runners](https://docs.github.com/en/actions/hosting-your-own-runners/managing-self-hosted-runners/about-self-hosted-runners) — runner model and security considerations.
