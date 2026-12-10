# Cybersecurity Home Lab

Infrastructure scripts, hardening notes, and operational playbooks for a **Cybersecurity Home Lab** focused on **Blue Team (SIEM / Threat Hunting / Detection Engineering)** and **Purple Team (Attack Simulation + Telemetry Validation)**.

> All documentation and contributions in this repository follow the standards in [CONTRIBUTING.md](CONTRIBUTING.md) and [AGENTS.md](AGENTS.md) (English-only, Conventional Commits, and strict secret hygiene).

---

## Architecture & Network Topology

The lab runs on **Oracle VirtualBox** using two virtual networks to isolate attack/telemetry traffic from host management access:

| Network / Interface | VirtualBox Mode | Subnet | Purpose |
| :--- | :--- | :--- | :--- |
| **NAT Network** (`enp0s3` on Ubuntu) | NAT Network (DHCP enabled) | `10.0.2.0/24` | Internal lab segment where VMs (SIEM, Targets, Attacker) communicate with each other and have controlled internet access for updates. |
| **Host-Only** (`enp0s8` on Ubuntu) | Host-Only Adapter | `192.168.56.0/24` | Dedicated management channel between the Host machine (Windows) and VMs for SSH (`22/tcp`) and Kibana (`5601/tcp`). |

### Critical VirtualBox Settings
As documented in [00-virtualbox-setup.md](docs/00-virtualbox-setup.md):
- **Promiscuous Mode: `Allow VMs`** on the NAT Network adapter — required so network monitoring tools (Suricata/Zeek) can passively inspect packets flowing between other VMs on the same virtual switch.
- **Bidirectional Clipboard & Drag-and-Drop disabled** — host isolation best practice to prevent accidental transfer of payloads, hashes, or credentials between guest VMs and the host OS.

---

## Current Environment Components

- **Ubuntu Server Provisioning Scripts:**
  - [base-bootstrap.sh](ubuntu-server/base-bootstrap.sh) — Minimal **Golden Image** bootstrap (system updates, essential CLI/network tools, UTC timezone, SSH, baseline UFW) designed to be run right before taking the **first VirtualBox snapshot**.
  - [siem-bootstrap.sh](ubuntu-server/tools/siem-bootstrap.sh) — Modular **SIEM / Manager** orchestrator that configures UFW (`5601/tcp`, `9200/tcp`, and `1514/udp` for `10.0.2.0/24`) and runs:
    - [install-docker.sh](ubuntu-server/tools/install-docker.sh) — Docker Engine + Compose plugin.
    - [install-elastic-stack.sh](ubuntu-server/tools/install-elastic-stack.sh) — Elastic 9.x APT repo, Elasticsearch, Kibana (`server.host: 0.0.0.0`), and Filebeat (optional `INSTALL_LOGSTASH=true`).
    - [install-auditd.sh](ubuntu-server/tools/install-auditd.sh) — `auditd`, `audispd-plugins`, persistent `/etc/audit/rules.d/custom-lab.rules`, and Filebeat `auditd`/`system` modules.
  - Installed SIEM stack: **Elasticsearch + Kibana + Filebeat** (`system` and `auditd` modules) + Linux kernel **`auditd`**.
- **Secret Management:**
  - [.gitignore](.gitignore) blocks `.env`, `.pass`/`.secret`/`.key` files, and `secrets/` directories to prevent accidental credential commits.

---

## Lab Guides & Roadmap

Guides are grouped by complementary tasks and separated by independent technology domains:

0. **[00 — VirtualBox Network & Hardening Setup](docs/00-virtualbox-setup.md)**  
   *Hypervisor foundation:* NAT Network (`10.0.2.0/24`), Host-Only (`192.168.56.0/24`), Promiscuous Mode, VM isolation, and snapshot strategy.

1. **[01 — SIEM Hardening, Auditd Persistence & Kibana Detection](docs/01-siem-hardening-and-auditd.md)**  
   *Complementary Ubuntu Server SIEM tasks:* persisting `auditd` rules via `/etc/audit/rules.d/`, understanding how Filebeat and Elasticsearch index `auditd.log.key`, writing KQL queries, creating Kibana detection rules, and taking a clean VirtualBox snapshot.

2. **[02 — Windows Endpoint Monitoring with Sysmon](docs/02-endpoint-monitoring-windows-sysmon.md)**  
   *Independent technology (Endpoint Blue Team):* why default Windows Event Logs are insufficient, installing **Sysmon** + **Winlogbeat** on a Windows VM in `10.0.2.0/24`, restricting UFW access on port `9200/tcp`, and validating telemetry in Kibana.

3. **[03 — Network Visibility with Suricata & Zeek](docs/03-network-visibility-suricata-zeek.md)**  
   *Independent technology (NIDS / NSM):* signature-based detection (Suricata) vs. protocol metadata telemetry (Zeek), leveraging VirtualBox Promiscuous Mode on `enp0s3`, ingesting `eve.json` via Filebeat, and correlating network + host events.

4. **[04 — Attacker VM (Kali Linux) & Purple Team Playbooks](docs/04-purple-team-kali-playbooks.md)**  
   *Independent technology/phase (Red & Purple Team):* deploying Kali Linux in `10.0.2.0/24`, spinning up vulnerable Docker targets, and running end-to-end **Attack → Telemetry → KQL → Detection Rule** exercises.
