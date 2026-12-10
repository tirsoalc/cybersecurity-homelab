# Oracle VirtualBox Lab Configuration & Hardening Guide

This document defines the required **Oracle VirtualBox** network, isolation, and snapshot settings for all VMs in the Cybersecurity Home Lab.

---

## 1. Why This VirtualBox Topology Is Used

A cybersecurity lab needs **two separate communication planes**:
1. **Lab / Attack Plane (`NAT Network` — `10.0.2.0/24`):**
   - Allows VMs (SIEM, Windows/Linux targets, Kali attacker) to talk to each other on an isolated virtual switch and reach the internet for package updates (`apt`, Suricata rules, Sysmon) without exposing guest services to your home LAN.
   - Matches the `10.0.2.0/24` subnet rules in [siem-bootstrap.sh](../ubuntu-server/tools/siem-bootstrap.sh).
2. **Host Management Plane (`Host-Only Adapter` — `192.168.56.0/24`):**
   - Gives your host OS (Windows) a direct, private route to the SIEM VM for SSH (`22/tcp`) and Kibana (`5601/tcp`), without placing the attacker/target VMs on the host-only management plane.

---

## 2. Global VirtualBox Network Setup (One-Time)

### A. Create the NAT Network (`10.0.2.0/24`)
1. Open **Oracle VirtualBox**.
2. Go to **File > Tools > Network Manager** (or **Preferences > Network** on older versions) > **NAT Networks** tab.
3. Click **Create** and configure:
   - **Name:** e.g., `CyberLab-NAT`
   - **IPv4 Prefix:** `10.0.2.0/24`
   - **Enable DHCP:** Checked (`Yes`)
4. Click **Apply**.

### B. Verify the Host-Only Network (`192.168.56.0/24`)
1. In **File > Tools > Network Manager > Host-Only Networks** tab, ensure `VirtualBox Host-Only Ethernet Adapter` exists (default IPv4 `192.168.56.1/24` with DHCP enabled on `192.168.56.100–254`).

---

## 3. Per-VM Network & Security Settings

### A. Ubuntu Server (SIEM / Manager)
| Setting | Location in VM Settings | Value | Purpose |
| :--- | :--- | :--- | :--- |
| **Adapter 1** | Network > Adapter 1 | Attached to: **NAT Network** (`CyberLab-NAT`) | Connects to `10.0.2.0/24` for VM-to-VM telemetry and package updates. |
| **Promiscuous Mode** | Adapter 1 > Advanced | **Allow VMs** | Required so NIDS/NSM tools (Suricata/Zeek) on `enp0s3` can sniff traffic between other VMs on `10.0.2.0/24`. |
| **Adapter 2** | Network > Adapter 2 | Attached to: **Host-Only Adapter** | Provides `192.168.56.x` (`enp0s8`) for SSH and Kibana access from the host. |
| **Shared Clipboard** | General > Advanced | **Disabled** | Prevents accidental copy/paste of credentials, payloads, or malware samples. |
| **Drag and Drop** | General > Advanced | **Disabled** | Prevents accidental file transfer between host and guest. |
| **Shared Folders** | Shared Folders | **None** (or temporary only) | Maintains strict filesystem isolation between host and lab VMs. |

### B. Target VMs (Windows / Vulnerable Linux) & Attacker VM (Kali)
- **Adapter 1:** **NAT Network** (`CyberLab-NAT` / `10.0.2.0/24`) only.
- **Adapter 2:** **Disabled** (keep attacker/target VMs off the Host-Only management network unless explicitly needed).
- **Shared Clipboard / Drag and Drop / Shared Folders:** **Disabled** (critical when handling exploits or malware samples).

---

## 4. Recommended Snapshot Strategy

1. **Snapshot 1 — `Base-Golden-Image`:**
   - Run [base-bootstrap.sh](../ubuntu-server/base-bootstrap.sh) on a fresh Ubuntu Server VM, power off (`sudo poweroff`), and take this snapshot.
   - Lets you clone or roll back to a clean, updated Ubuntu Server in seconds.
2. **Snapshot 2 — `SIEM-Base-Healthy`:**
   - Taken after completing [siem-bootstrap.sh](../ubuntu-server/tools/siem-bootstrap.sh), Kibana enrollment, and `auditd` persistence ([Guide 01](01-siem-hardening-and-auditd.md)).

---

## 5. Verification

After booting the Ubuntu Server SIEM VM, verify both interfaces and connectivity:

```bash
# Confirm enp0s3 (10.0.2.x) and enp0s8 (192.168.56.x) are UP
ip -4 -br addr show

# Confirm outbound internet via NAT Network
ping -c 2 1.1.1.1

# Confirm UFW is active
sudo ufw status verbose
```

From the Windows host, confirm management access over Host-Only:
```powershell
ssh ubuntu-vm
```
