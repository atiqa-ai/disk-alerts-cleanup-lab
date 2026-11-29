#!/usr/bin/env bash
set -Eeuo pipefail

# Configures EXISTING Alertmanager (Ubuntu systemd installation) to send
# disk-lab alerts to a user-provisioned Mattermost incoming webhook.
# This installer never starts a Mattermost server on the RAM-constrained host.
ALLOW_HTTP=0
if [[ "${1:-}" == '--allow-http-lab' ]]; then ALLOW_HTTP=1; elif [[ $# -gt 0 ]]; then
  echo 'Usage: sudo bash scripts/host/configure-mattermost.sh [--allow-http-lab]' >&2
  exit 2
fi
if (( EUID != 0 )); then echo 'Run with sudo.' >&2; exit 1; fi
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)
HOST=$(hostname -s)
if [[ "$HOST" != 'mavkaaa-R14P-Series' ]]; then
  echo "REFUSED: this package targets the physical host mavkaaa-R14P-Series, got '$HOST'." >&2
  exit 1
fi
for cmd in amtool curl getent id install python3 systemctl; do
  command -v "$cmd" >/dev/null || { echo "Missing: $cmd" >&2; exit 1; }
done
systemctl is-active --quiet prometheus-alertmanager || { echo 'Alertmanager not active.' >&2; exit 1; }
curl -fsS --max-time 5 http://127.0.0.1:9093/-/ready >/dev/null
read -r -s -p 'Paste Mattermost incoming webhook URL (hidden): ' URL < /dev/tty
printf '\n'
[[ -n "$URL" ]] || { echo 'No webhook supplied. Existing routing unchanged.' >&2; exit 1; }
# Validate URL without placing it in the shell command line, files in the project,
# printed output, or process environment.
if ! printf '%s\n' "$URL" | python3 -c '
import sys
from urllib.parse import urlsplit
url=sys.stdin.read().strip()
p=urlsplit(url)
valid=(p.scheme in ("https","http") and bool(p.hostname)
       and p.path.startswith("/hooks/") and len(p.path)>len("/hooks/")
       and not p.username and not p.password and not p.fragment)
sys.exit(0 if valid else 1)
'; then
  echo 'Invalid Mattermost webhook URL format; expected https://server/hooks/TOKEN.' >&2
  exit 1
fi
if [[ "$URL" == http://* && $ALLOW_HTTP -ne 1 ]]; then
  echo 'HTTP webhook refused: use HTTPS or explicitly pass --allow-http-lab for an isolated lab.' >&2
  exit 1
fi

AM_USER=$(systemctl show --property=User --value prometheus-alertmanager)
if [[ -z "$AM_USER" ]]; then AM_USER=root; fi
id "$AM_USER" >/dev/null || { echo "Unknown Alertmanager user: $AM_USER" >&2; exit 1; }
AM_GROUP=$(id -gn "$AM_USER")
SECRET_DIR=/etc/prometheus/secrets
SECRET_FILE="$SECRET_DIR/mattermost-webhook-url"
install -d -m 0750 -o root -g "$AM_GROUP" "$SECRET_DIR"
BACKUP="/var/backups/disk-lab/alertmanager-$(date -u +%Y%m%dT%H%M%SZ)-$$"
install -d -m 0700 "$BACKUP"
cp -a /etc/prometheus/alertmanager.yml "$BACKUP/alertmanager.yml"
if [[ -e "$SECRET_FILE" ]]; then cp -a "$SECRET_FILE" "$BACKUP/mattermost-webhook-url"; else : > "$BACKUP/secret-absent"; fi

rollback_on_failure() {
  echo 'Configuration failed; restoring previous Alertmanager config.' >&2
  cp -a "$BACKUP/alertmanager.yml" /etc/prometheus/alertmanager.yml || true
  if [[ -f "$BACKUP/mattermost-webhook-url" ]]; then
    cp -a "$BACKUP/mattermost-webhook-url" "$SECRET_FILE" || true
  elif [[ -f "$BACKUP/secret-absent" ]]; then
    rm -f "$SECRET_FILE" || true
  fi
  systemctl reload prometheus-alertmanager || true
}
trap rollback_on_failure ERR
umask 077
install -m 0640 -o root -g "$AM_GROUP" /dev/null "$SECRET_FILE"
printf '%s\n' "$URL" > "$SECRET_FILE"
unset URL
install -m 0644 -o root -g root "$ROOT/config/alertmanager/mattermost.yml" /etc/prometheus/alertmanager.yml
amtool check-config /etc/prometheus/alertmanager.yml
systemctl reload prometheus-alertmanager
curl -fsS --max-time 5 http://127.0.0.1:9093/-/ready >/dev/null
trap - ERR

echo 'PASS: Alertmanager reloaded with Mattermost Slack-compatible receiver.'
echo 'Mattermost message delivery is NOT yet verified: run scripts/host/send-test-alert.sh.'
echo "Private rollback backup: $BACKUP"
