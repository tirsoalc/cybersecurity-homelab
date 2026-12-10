# 04 — Attacker VM (Kali Linux) & Purple Team Playbooks

This guide covers deploying an **attacker VM (Kali Linux)** on the isolated `10.0.2.0/24` NAT Network, spinning up vulnerable Docker targets on the Ubuntu Server, and running repeatable **Purple Team** exercises.

---

## 1. What Is Purple Teaming & Why Structure the Lab This Way?

- **Red Team** validates offensive techniques (reconnaissance, brute force, exploitation, persistence).
- **Blue Team** monitors telemetry, investigates alerts, and engineers detection rules.
- **Purple Team** closes the feedback loop in four repeatable steps:
  1. **Execute a technique** (mapped to MITRE ATT&CK, e.g., `T1046`, `T1110`).
  2. **Inspect raw telemetry** (verify whether `auditd`, `auth.log`, Sysmon, or Suricata captured it).
  3. **Hunt in Kibana (KQL)** to identify the exact fields that expose the behavior.
  4. **Codify a detection rule** so future executions trigger an automatic alert.

---

## 2. Kali Linux VM Setup in VirtualBox

- **Network:** Attach **Adapter 1** to **NAT Network (`10.0.2.0/24`)** so Kali receives a `10.0.2.x` DHCP address and can reach the Ubuntu Server (`10.0.2.3`) and any target VMs.
- **Isolation:** Disable **Shared Clipboard** and **Drag-and-Drop** when handling real payloads.
- **Target Discipline:** Always verify the target IP (`10.0.2.x`) before launching `nmap`, `hydra`, or web fuzzers so traffic stays inside the lab.

---

## 3. Quick Vulnerable Target via Docker (Optional)

[siem-bootstrap.sh](../ubuntu-server/tools/siem-bootstrap.sh) already installs and enables **Docker**. You can spin up a deliberately vulnerable web app (e.g., **OWASP Juice Shop**) restricted to the NAT Network:

```bash
# Bind to the NAT interface IP only:
docker run -d --name juice-shop -p 10.0.2.3:3000:3000 bkimminich/juice-shop

# Allow port 3000 in UFW from the NAT subnet only:
sudo ufw allow from 10.0.2.0/24 to any port 3000 proto tcp
```
*(Clean up after testing with `docker stop juice-shop && docker rm juice-shop`.)*

---

## 4. Practical Playbooks (Attack → Telemetry → Detection)

### Playbook 1: Network Service Discovery / Port Scan (`MITRE ATT&CK: T1046`)
- **On Kali Linux:**
  ```bash
  nmap -sS -sV -p 22,80,3000,5601,9200 10.0.2.3
  ```
- **Expected Telemetry:**
  - **Suricata (if enabled):** `ET SCAN ...` alerts in `/var/log/suricata/eve.json`.
  - **UFW / Kernel (`/var/log/kern.log`):** `[UFW BLOCK]` entries for closed ports (e.g., `80`).
- **Kibana KQL Query:**
  ```text
  event.module: "suricata" and event.kind: "alert"
  ```
  Or for firewall drops (if syslog is ingested):
  ```text
  message: *"UFW BLOCK"* and source.ip: "10.0.2.*"
  ```

---

### Playbook 2: SSH Brute Force (`MITRE ATT&CK: T1110`)
- **On Kali Linux (cancel with `Ctrl+C` after ~10–15 attempts):**
  ```bash
  hydra -l handlez -P /usr/share/wordlists/rockyou.txt -t 4 ssh://10.0.2.3
  ```
- **Expected Telemetry:**
  - **`/var/log/auth.log` (Filebeat `system` module):** Repeated `Failed password for handlez from 10.0.2.x`.
- **Kibana KQL Query (`filebeat-*`):**
  ```text
  event.dataset: "system.auth" and message: *"Failed password"*
  ```
- **Blue Team Action:** Create a **Threshold** detection rule in Kibana Security alerting when `>= 5` failures occur from the same `source.ip` within 5 minutes.

---

### Playbook 3: Linux Host Post-Exploitation & Enumeration (`MITRE ATT&CK: T1087 / T1098`)
- **Simulation (on an active SSH session to the Linux target):**
  1. Touch or modify a monitored identity file:
     ```bash
     sudo touch /etc/passwd
     ```
  2. Run a monitored network utility:
     ```bash
     curl -I http://10.0.2.3:5601
     ```
- **Expected Telemetry (`auditd` rules from [Guide 01](01-siem-hardening-and-auditd.md)):**
  - Events in `/var/log/audit/audit.log` tagged with `key="identity_changes"` and `key="network_tools"`.
- **Kibana KQL Query (`filebeat-*`):**
  ```text
  auditd.log.key: (*identity_changes* or *network_tools* or *priv_esc*)
  ```
- **What to Inspect:** Check `user.audit.id` / `auditd.log.AUID` (the original logged-in user before `sudo`), `process.executable`, and `auditd.log.SYSCALL`.

---

## 5. Lab Maintenance Best Practices

- **Document every exercise:** Record the command executed, the generated log source, and the KQL query that detects it.
- **Keep secrets out of Git:** Store test credentials only inside `secrets/` (ignored by [.gitignore](../.gitignore)).
- **Snapshot before destructive tests:** Take a VirtualBox snapshot before running aggressive exploits or upgrading the Elastic stack.
