# Verification plan and acceptance status

**Evidence date:** 29 Nov 2026. Results below were transcribed from operator-provided console outputs and screenshots. They are **not direct remote verification** of the current machines.

| ID | Test | Observed outcome | Status |
|---|---|---|---|
| T01 | Prometheus readiness and targets | Prometheus / Alertmanager ready; CI VM, Nomad VM, Nomad, Prometheus targets UP | PASS |
| T02 | Warning at >=80% | VM1 alert fired; VM2 `ALERTS` historical range 4 firing samples | PASS |
| T03 | Critical at >=90% | VM1 critical alert fired | PASS |
| T04 | Predicted exhaustion rule | `promtool` rule tests reported SUCCESS; actual prediction fired, then inactive | PASS (rule behavior) |
| T05 | Mattermost real delivery | VM2 warning FIRING+RESOLVED; prediction FIRING+RESOLVED visible | PASS |
| T06 | VM1 controlled cleanup | 41,996 KiB available space gained = 41.01 MiB | PASS |
| T07 | VM1 production 80% cleanup | Installed service exit 0 at 80%; reclaimed 0 KiB in this run | PASS (execution) |
| T08 | VM2 production 80% cleanup | Installed service exit 0 at 80%; reclaimed 0 KiB in this run | PASS (execution) |
| T09 | VM1 live CI protection | Actual `Runner.Worker` detected; cleanup skipped; workflow run `46285627229` success | PASS |
| T10 | VM2 live Nomad protection | Real Nomad allocation/container running; cleanup skipped | PASS |
| T11 | VM1 automatic hourly timer | 16:00:02 UTC successful service; 53%, below threshold, skip | PASS |
| T12 | VM2 automatic hourly timer | 16:00:05 UTC successful service; 61%, below threshold, skip | PASS |
| T13 | Current prediction recovery | Rule `inactive`, health `ok`; Mattermost RESOLVED visible | PASS |
| T14 | Recent Alertmanager error inspection | No matching recent log lines in searched period; older cumulative client errors remain | LIMITED |
| T15 | Exporter-down notification path | Explicit `target-down` alert not found by limited expression search; no controlled outage test | NOT VERIFIED / OUTSIDE 3-ALERT MINIMUM |
| T16 | Guaranteed 24h advance notice | Not scientifically established by lab data; abrupt fills may give false positives | NOT CLAIMED |
| T17 | Zero eligible reclaim pool | VM2 cleanup executed, reclaimed 0 KiB; did not delete protected data | PASS (safe no-op) |
| T18 | Project freshly deployed from final GitHub package | New consolidated package not yet re-deployed from scratch | NOT VERIFIED |

## Offline validation

```bash
# Does not touch real Docker objects. Apply-mode mocks run as root.
sudo python3 -m unittest discover -s tests -p 'test_*.py' -v

# Prometheus test suite uses existing prom/prometheus:v3.13.5 image on physical host
bash acceptance/host/test-rule-file.sh
```

## Live acceptance (lab only)

| Machine | Script | Risk / precondition |
|---|---|---|
| Physical host | `acceptance/host/check-live.py` | Read-only; services must already exist |
| Physical host | `acceptance/host/test-resolved-transport.py` | Posts synthetic alert; manual Mattermost confirmation required |
| Physical host | `acceptance/host/nomad-live-guard.sh start|verify|stop` | Creates/stops only dedicated Nomad test job; check node is ready |
| VM1 | `acceptance/vm1/real-ci-guard-test.sh` | Only while actual GitHub Actions worker active; temporary 50% test config; cleanup must skip |
| VM1 | `acceptance/vm1/production_threshold.sh ci` | **Writes temporary large file and runs real cleanup**; safety preflight required |
| VM2 | `acceptance/vm2/live_nomad_guard.sh` | With dedicated real Nomad job running; cleanup must skip |
| VM2 | `acceptance/vm2/production_threshold.sh nomad --observe-warning` | **Writes temporary large file and runs real cleanup**; require no alloc directories or running Docker containers |

**Do not rerun successful live tests just to generate screenshots.** Use existing recorded logs in `docs/EVIDENCE.md`.

## Measurement definitions

- Reclaimed space = `Available after - Available before`; report KiB/MiB, not a speculative percentage improvement.
- Passing a guard means no prune occurred while protected workload was active.
- Timer PASS means a recorded systemd-triggered service exit, not proof that cache was reclaimed during that automatic invocation.
- A real Alertmanager message can prove delivery; notifier counter increments alone do not identify a specific alert.
