#!/usr/bin/env bash
# Installs Docker Engine and Docker Compose plugin from the official Docker APT repository.
set -euo pipefail

log() { echo -e "\n\033[1;32m[+] $1\033[0m"; }
err() { echo -e "\n\033[1;31m[x] $1\033[0m" >&2; exit 1; }

if [[ "${EUID}" -eq 0 ]]; then
  err "Run this script as a standard user with sudo privileges, not as root."
fi

sudo -v

log "Configuring official Docker APT repository..."
sudo apt-get update
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y ca-certificates curl gnupg
sudo install -m 0755 -d /etc/apt/keyrings
sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
sudo chmod a+r /etc/apt/keyrings/docker.asc

CODENAME="$(. /etc/os-release && echo "${UBUNTU_CODENAME:-${VERSION_CODENAME:-noble}}")"

cat <<EOF | sudo tee /etc/apt/sources.list.d/docker.sources >/dev/null
Types: deb
URIs: https://download.docker.com/linux/ubuntu
Suites: ${CODENAME}
Components: stable
Signed-By: /etc/apt/keyrings/docker.asc
EOF

log "Installing Docker Engine and Compose plugin..."
sudo apt-get update
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y \
  docker-ce \
  docker-ce-cli \
  containerd.io \
  docker-buildx-plugin \
  docker-compose-plugin

sudo systemctl enable --now docker

if ! id -nG "${USER}" | grep -qw docker; then
  sudo usermod -aG docker "${USER}"
  log "Added '${USER}' to the 'docker' group (re-login required for group change)."
fi

docker --version
sudo systemctl is-active docker || true
