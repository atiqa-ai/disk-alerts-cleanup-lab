# Source provenance

The repository was assembled from conversation-supplied source archives on 2026-11-29. Live VM files were not fetched during this packaging run.

| File copied | Source archive | Original SHA-256 |
|---|---|---|
| `bin/disk-lab-cleanup` | `disk-lab-vm2-nomad-client-phase3-complete.zip` | `cf8410086977694a7a35c24e5c1befa63484c3c5522152a56bdf4e92ee229ed9` |
| `config/prometheus/disk-lab-alerts.yml` | `disk-alerts-cleanup-phases-2-3.zip` | `3c1318470d80aa8105a872103411ea077db9bfcf58b5b4695b464f3d4bb62a1f` |
| `config/alertmanager/mattermost.yml` | `disk-alerts-cleanup-phases-2-3.zip` | `347c35de031d057e09ae0b8f4fa092d871399191b6047e50bbc4f37f83ea9f00` |
| `scripts/vm/install.sh` | `disk-alerts-cleanup-phases-2-3.zip` | `8a6b9171c90f69027c72175b3ac8cf05b232a05ed150b4d7d57c681823b32b6a` |
| `tests/test_cleanup.py` | `disk-lab-vm2-nomad-client-phase3-complete.zip` | `fac85fe31f32cbdeb3c7968c22ad93e69b342b04c8bf72f1ed6a1acf0aa3100d` |

## Differences needing operator review

- VM2 received an explicit allocation-guard patch during live tests; the bundled canonical script includes equivalent conservative allocation checking.
- The bundled Dockerfile is a **new minimal fixture**; the actual original GitHub Dockerfile was not in the supplied local archives.
- Any installed Alertmanager configuration could differ from the reference template; do not replace it blindly.
- Acceptance scripts are copies from previously delivered packages; they must be reviewed before any destructive manual test.
