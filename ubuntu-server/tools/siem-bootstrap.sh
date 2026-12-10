#!/usr/bin/env bash
# Main SIEM orchestrator script for Ubuntu Server.
# Calls modular installers under ubuntu-server/tools/ and configures UFW rules
# for Kibana, Elasticsearch ingestion from the NAT lab subnet, and optional Syslog.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

INSTALL_DOCKER="${INSTALL_DOCKER:-true}"
INSTALL_ELASTIC="${INSTALL_ELASTIC:-true}"
INSTALL_AUDITD="${INSTALL_AUDITD:-true}"

ENABLE_KIBANA_PORT="${ENABLE_KIBANA_PORT:-true}"
ENABLE_ELASTIC_PORT="${ENABLE_ELASTIC_PORT:-true}"
ENABLE_AGENT_PORT="${ENABLE_AGENT_PORT:-true}"
LAB_NAT_SUBNET="${LAB_NAT_SUBNET:-10.0.2.0/24}"

log() { echo -e "\n\033[1;32m[+] $1\033[0m"; }
err() { echo -e "\n\033[1;31m[x] $1\033[0m" >&2; exit 1; }

if [[ "${EUID}" -eq 0 ]]; then
  err "Run this script as a standard user with sudo privileges, not as root."
fi

sudo -v

log "Updating system packages and installing base utilities..."
sudo apt-get update
sudo DEBIAN_FRONTEND=noninteractive apt-get upgrade -y
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y ca-certificates curl gnupg htop ufw

if [[ "${INSTALL_DOCKER}" == "true" ]]; then
  bash "${SCRIPT_DIR}/install-docker.sh"
fi

if [[ "${INSTALL_ELASTIC}" == "true" ]]; then
  bash "${SCRIPT_DIR}/install-elastic-stack.sh"
fi

if [[ "${INSTALL_AUDITD}" == "true" ]]; then
  bash "${SCRIPT_DIR}/install-auditd.sh"
fi

log "Configuring UFW firewall rules for SIEM..."
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow OpenSSH

if [[ "${ENABLE_KIBANA_PORT}" == "true" ]]; then
  sudo ufw allow 5601/tcp
fi

if [[ "${ENABLE_ELASTIC_PORT}" == "true" ]]; then
  sudo ufw allow from "${LAB_NAT_SUBNET}" to any port 9200 proto tcp
fi

if [[ "${ENABLE_AGENT_PORT}" == "true" ]]; then
  sudo ufw allow from "${LAB_NAT_SUBNET}" to any port 1514 proto udp
fi

sudo ufw --force enable

log "SIEM environment status:"
ip -4 -br addr show || true
echo ""
sudo ufw status verbose
