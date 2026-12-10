# 03 — Network Visibility with Suricata & Zeek

This guide explains how to add **Network Intrusion Detection (NIDS)** and **Network Security Monitoring (NSM)** on the Ubuntu Server's NAT Network interface (`enp0s3` / `10.0.2.0/24`), taking advantage of VirtualBox **Promiscuous Mode**.

---

## 1. Suricata vs. Zeek: Purpose & Differences

Although both tools passively sniff network traffic, they serve complementary roles:

- **Suricata (NIDS — Signature-Based Detection):**
  - Inspects packets against **detection signatures** (e.g., *Emerging Threats Open*).
  - Generates structured JSON alerts (`/var/log/suricata/eve.json`) whenever traffic matches a known attack pattern (Nmap scans, HTTP exploits, C2 signatures), alongside basic DNS/HTTP/TLS/Flow logs.
- **Zeek (NSM — Protocol Metadata & Threat Hunting):**
  - Focuses on **rich protocol telemetry** rather than signatures.
  - Produces structured protocol logs (`conn.log`, `dns.log`, `http.log`, `ssl.log`, `files.log`) ideal for hunting questions like *"Which domains did this VM query in the last 24h?"* or *"Is there periodic beaconing?"* even when no signature exists.

> **Lab Recommendation:** Start with **Suricata** (lightweight, native Filebeat `suricata` module). Add **Zeek** later if your VM has spare RAM/CPU.

---

## 2. Why VirtualBox Promiscuous Mode Is Required

By default, a virtual NIC (`enp0s3`) drops Ethernet frames whose destination MAC does not match its own.  
Because **`Promiscuous Mode: Allow VMs`** is enabled on the NAT Network adapter ([00-virtualbox-setup.md](00-virtualbox-setup.md)), VirtualBox delivers copies of frames exchanged between **other VMs** on `10.0.2.0/24` (e.g., Kali ↔ Windows) to the Ubuntu Server for inspection.

---

## 3. Installing & Configuring Suricata (Ubuntu Server)

### Scope of Changes
- Install `suricata` and fetch rules via `suricata-update`.
- Configure `HOME_NET: "[10.0.2.0/24]"` and `af-packet` capture on `enp0s3` in `/etc/suricata/suricata.yaml`.
- Enable Filebeat's `suricata` module to ingest `/var/log/suricata/eve.json`.

### Step-by-Step Instructions

1. **Install Suricata:**
   ```bash
   sudo apt-get update
   sudo apt-get install -y suricata
   ```

2. **Download Emerging Threats Open rules:**
   ```bash
   sudo suricata-update
   ```
   *(Writes compiled rules to `/var/lib/suricata/rules/suricata.rules`.)*

3. **Configure `/etc/suricata/suricata.yaml`:**
   Edit the file (`sudo nano /etc/suricata/suricata.yaml`) and verify two sections:
   - **`HOME_NET`** matches the lab subnet:
     ```yaml
     vars:
       address-groups:
         HOME_NET: "[10.0.2.0/24]"
         EXTERNAL_NET: "!$HOME_NET"
     ```
   - **`af-packet`** listens on `enp0s3` (NAT Network interface, **not** `enp0s8`):
     ```yaml
     af-packet:
       - interface: enp0s3
     ```
   - Confirm `eve-log` is `enabled: yes` and writing to `/var/log/suricata/eve.json`.

4. **Test configuration syntax and start the service:**
   ```bash
   sudo suricata -T -c /etc/suricata/suricata.yaml
   sudo systemctl enable --now suricata
   sudo systemctl status suricata
   ```

5. **Trigger a safe test alert:**
   ```bash
   curl -s http://testmynids.org/uid/index.html
   sudo tail -n 10 /var/log/suricata/eve.json
   ```

---

## 4. Integrating Suricata with Filebeat & Kibana

1. **Enable the Filebeat `suricata` module:**
   ```bash
   sudo filebeat modules enable suricata
   ```

2. **Verify `/etc/filebeat/modules.d/suricata.yml`:**
   ```yaml
   - module: suricata
     eve:
       enabled: true
       var.paths: ["/var/log/suricata/eve.json"]
   ```

3. **Load ingest pipelines and restart Filebeat:**
   ```bash
   sudo filebeat setup --pipelines --modules suricata
   sudo systemctl restart filebeat
   ```

4. **Verify in Kibana (`filebeat-*`):**
   - All Suricata events:
     ```text
     event.module: "suricata"
     ```
   - Intrusion alerts only:
     ```text
     event.module: "suricata" and event.kind: "alert"
     ```

---

## 5. Optional Next Step: Adding Zeek

When you are ready for full connection and protocol metadata:
- Install Zeek (natively or via Docker with `network_mode: host` sniffing `enp0s3`) configured for JSON output (`@load policy/tuning/json-logs.zeek`).
- Enable Filebeat's `zeek` module (`sudo filebeat modules enable zeek`) pointing to `/opt/zeek/logs/current/`.
- Correlate Suricata alerts (`event.module: "suricata"`), Zeek flows (`event.module: "zeek"`), and host telemetry (`event.module: "auditd"` or `winlogbeat-*`) in the same Kibana timeline.
