#!/usr/bin/env bash
# Installs auditd + audispd-plugins, deploys persistent baseline lab audit rules,
# and enables Filebeat's auditd and system modules when Filebeat is present.
set -euo pipefail

RULES_FILE="/etc/audit/rules.d/custom-lab.rules"

log() { echo -e "\n\033[1;32m[+] $1\033[0m"; }
err() { echo -e "\n\033[1;31m[x] $1\033[0m" >&2; exit 1; }

if [[ "${EUID}" -eq 0 ]]; then
  err "Run this script as a standard user with sudo privileges, not as root."
fi

sudo -v

log "Installing auditd and audispd-plugins..."
sudo apt-get update
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y auditd audispd-plugins

log "Writing persistent audit rules to ${RULES_FILE}..."
cat <<'EOF' | sudo tee "${RULES_FILE}" >/dev/null
## Monitor changes to identity and privilege files
-w /etc/passwd -p wa -k identity_changes
-w /etc/group -p wa -k identity_changes
-w /etc/shadow -p wa -k identity_changes
-w /etc/gshadow -p wa -k identity_changes
-w /etc/sudoers -p wa -k sudoers_changes
-w /etc/sudoers.d/ -p wa -k sudoers_changes

## Monitor SSH daemon configuration changes
-w /etc/ssh/sshd_config -p wa -k sshd_config_changes

## Monitor privilege escalation and network download tools
-w /usr/bin/sudo -p x -k priv_esc
-w /usr/bin/curl -p x -k network_tools
-w /usr/bin/wget -p x -k network_tools

## Audit command execution (execve) by interactive users (auid >= 1000)
-a always,exit -F arch=b64 -S execve -F auid>=1000 -F auid!=4294967295 -k user_commands
EOF

log "Loading audit rules and enabling auditd service..."
sudo augenrules --load
sudo systemctl enable --now auditd
sudo systemctl restart auditd

if command -v filebeat >/dev/null 2>&1; then
  log "Enabling Filebeat auditd and system modules..."
  sudo filebeat modules enable auditd system || true
fi

log "Active auditd rules:"
sudo auditctl -l
