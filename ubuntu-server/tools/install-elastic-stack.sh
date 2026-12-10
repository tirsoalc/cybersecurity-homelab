#!/usr/bin/env bash
# Installs Elastic Stack 9.x (Elasticsearch, Kibana, Filebeat; optional Logstash)
# from the official Elastic APT repository and configures Kibana for Host-Only/LAN access.
set -euo pipefail

INSTALL_LOGSTASH="${INSTALL_LOGSTASH:-false}"
KIBANA_HOST="${KIBANA_HOST:-0.0.0.0}"

log() { echo -e "\n\033[1;32m[+] $1\033[0m"; }
err() { echo -e "\n\033[1;31m[x] $1\033[0m" >&2; exit 1; }

if [[ "${EUID}" -eq 0 ]]; then
  err "Run this script as a standard user with sudo privileges, not as root."
fi

sudo -v

log "Configuring Elastic 9.x APT repository..."
sudo apt-get update
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y apt-transport-https curl gnupg
sudo install -m 0755 -d /usr/share/keyrings

curl -fsSL https://artifacts.elastic.co/GPG-KEY-elasticsearch | \
  sudo gpg --dearmor --yes -o /usr/share/keyrings/elasticsearch-keyring.gpg

echo "deb [signed-by=/usr/share/keyrings/elasticsearch-keyring.gpg] https://artifacts.elastic.co/packages/9.x/apt stable main" | \
  sudo tee /etc/apt/sources.list.d/elastic-9.x.list >/dev/null

log "Installing Elasticsearch, Kibana, and Filebeat..."
sudo apt-get update
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y \
  elasticsearch \
  kibana \
  filebeat

if [[ "${INSTALL_LOGSTASH}" == "true" ]]; then
  log "Installing optional Logstash package..."
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y logstash
fi

log "Configuring Kibana server.host=${KIBANA_HOST}..."
if grep -qE '^\s*#?\s*server\.host:' /etc/kibana/kibana.yml; then
  sudo sed -i "s|^\s*#\?\s*server\.host:.*|server.host: \"${KIBANA_HOST}\"|" /etc/kibana/kibana.yml
else
  echo "server.host: \"${KIBANA_HOST}\"" | sudo tee -a /etc/kibana/kibana.yml >/dev/null
fi

log "Enabling and starting Elasticsearch, Kibana, and Filebeat..."
sudo systemctl daemon-reload
sudo systemctl enable --now elasticsearch
sudo systemctl enable --now kibana
sudo systemctl enable filebeat

log "Elastic Stack status:"
for svc in elasticsearch kibana filebeat; do
  echo "  ${svc}: active=$(systemctl is-active "${svc}" || true), enabled=$(systemctl is-enabled "${svc}" || true)"
done

echo ""
echo "Next steps (manual/one-time):"
echo "  1. Reset elastic password if needed: sudo /usr/share/elasticsearch/bin/elasticsearch-reset-password -u elastic"
echo "  2. Generate Kibana enrollment token: sudo /usr/share/elasticsearch/bin/elasticsearch-create-enrollment-token -s kibana"
echo "  3. Configure /etc/filebeat/filebeat.yml credentials and run: sudo filebeat setup -e && sudo systemctl restart filebeat"
