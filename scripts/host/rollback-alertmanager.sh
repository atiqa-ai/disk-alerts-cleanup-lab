#!/usr/bin/env bash
set -Eeuo pipefail
BACKUP="${1:-}"
if (( EUID != 0 )) || [[ "$BACKUP" != /var/backups/disk-lab/alertmanager-* || ! -f "$BACKUP/alertmanager.yml" ]]; then
  echo 'Usage: sudo bash scripts/host/rollback-alertmanager.sh /var/backups/disk-lab/alertmanager-<timestamp>' >&2
  exit 2
fi
cp -a "$BACKUP/alertmanager.yml" /etc/prometheus/alertmanager.yml
SECRET_FILE=/etc/prometheus/secrets/mattermost-webhook-url
if [[ -f "$BACKUP/mattermost-webhook-url" ]]; then
  cp -a "$BACKUP/mattermost-webhook-url" "$SECRET_FILE"
elif [[ -f "$BACKUP/secret-absent" ]]; then
  rm -f "$SECRET_FILE"
fi
amtool check-config /etc/prometheus/alertmanager.yml
systemctl reload prometheus-alertmanager
curl -fsS --max-time 5 http://127.0.0.1:9093/-/ready >/dev/null
echo "Restored Alertmanager configuration from $BACKUP"
