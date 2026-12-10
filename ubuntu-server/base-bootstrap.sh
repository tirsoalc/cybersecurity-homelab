#!/usr/bin/env bash
# Base bootstrap script for a fresh Ubuntu Server VM before taking the first
# VirtualBox "Golden Image" snapshot. Installs essential CLI/network utilities,
# enables SSH, configures a baseline UFW firewall, and cleans apt caches.
set -euo pipefail

log() { echo -e "\n\033[1;32m[+] $1\033[0m"; }
err() { echo -e "\n\033[1;31m[x] $1\033[0m" >&2; exit 1; }

if [[ "${EUID}" -eq 0 ]]; then
  err "Run this script as a standard user with sudo privileges, not as root."
fi

sudo -v

log "Updating package index and upgrading installed packages..."
sudo apt-get update
sudo DEBIAN_FRONTEND=noninteractive apt-get upgrade -y

log "Installing baseline administration and diagnostic tools..."
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y \
  ca-certificates \
  curl \
  wget \
  gnupg \
  git \
  vim \
  nano \
  htop \
  tmux \
  unzip \
  jq \
  net-tools \
  dnsutils \
  tcpdump \
  openssh-server \
  ufw

log "Ensuring SSH service is enabled and running..."
sudo systemctl enable --now ssh

log "Setting system timezone to UTC for consistent log correlation..."
sudo timedatectl set-timezone UTC || true

log "Configuring baseline UFW firewall (deny incoming, allow SSH)..."
sudo ufw default deny incoming
sudo ufw default allow outgoing
sudo ufw allow OpenSSH
sudo ufw --force enable

log "Cleaning up apt cache before snapshot..."
sudo apt-get autoremove -y
sudo apt-get clean

log "Base environment ready for initial VirtualBox snapshot:"
ip -4 -br addr show || true
echo ""
sudo systemctl is-active ssh || true
sudo ufw status verbose
echo ""
echo "Next step: power off the VM ('sudo poweroff') and take your base VirtualBox snapshot."
