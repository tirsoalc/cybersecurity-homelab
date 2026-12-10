# 01 — SIEM Hardening, Auditd Persistence & Kibana Detection

This guide covers complementary tasks on the **Ubuntu Server SIEM VM** running **Linux Audit (`auditd`)**, **Filebeat**, **Elasticsearch**, and **Kibana**.

---

## 1. Why These Technologies Work Together

- **`auditd` (Kernel Auditing):** Integrates directly with the Linux kernel audit subsystem. Unlike standard application logs, it intercepts **system calls (syscalls)** such as `openat`, `execve`, `chmod`, and `setuid`. Even if an attacker executes binaries directly without an interactive shell, the kernel still logs the activity.
- **Filebeat (Log Shipper):** `auditd` only writes raw events to `/var/log/audit/audit.log`. Filebeat tails that file (`auditd` module) along with OS logs such as `/var/log/auth.log` (`system` module), normalizes events into **ECS (Elastic Common Schema)**, and ships them over HTTPS to Elasticsearch.
- **Elasticsearch & Kibana:** Elasticsearch indexes and stores the telemetry; Kibana provides the UI for threat hunting (**Discover**), dashboards, and automated **Detection Rules**.

---

## 2. Persisting `auditd` Rules Across Reboots

### Why This Is Needed
Rules added ad-hoc with `sudo auditctl -w ...` are stored **only in kernel memory** and are lost on reboot. To persist them, `auditd` reads `.rules` files from `/etc/audit/rules.d/` and compiles them into `/etc/audit/audit.rules` via `augenrules`.

### Scope of Changes
- Create `/etc/audit/rules.d/custom-lab.rules`.
- Compile and reload the rule set into the running `auditd` service.

### Step-by-Step Instructions

1. Create the custom rules file:
   ```bash
   sudo nano /etc/audit/rules.d/custom-lab.rules
   ```

2. Add a balanced baseline rule set (focusing on integrity changes and command execution while avoiding high-noise read watches):
   ```text
   ## Monitor changes to identity and privilege files
   -w /etc/passwd -p wa -k identity_changes
   -w /etc/group -p wa -k identity_changes
   -w /etc/shadow -p wa -k identity_changes
   -w /etc/gshadow -p wa -k identity_changes
   -w /etc/sudoers -p wa -k sudoers_changes
   -w /etc/sudoers.d/ -p wa -k sudoers_changes

   ## Monitor SSH daemon configuration changes
   -w /etc/ssh/sshd_config -p wa -k sshd_config_changes

   ## Monitor privilege escalation and suspicious download utilities
   -w /usr/bin/sudo -p x -k priv_esc
   -w /usr/bin/curl -p x -k network_tools
   -w /usr/bin/wget -p x -k network_tools

   ## Audit command execution (execve) by interactive users (auid >= 1000)
   -a always,exit -F arch=b64 -S execve -F auid>=1000 -F auid!=4294967295 -k user_commands
   ```

   **Flag breakdown:**
   - `-w <path>`: Watches a file or directory.
   - `-p wa` / `-p x`: Permissions to audit (`r` read, `w` write, `a` attribute change, `x` execute). Avoid `r` on `/etc/passwd` for continuous monitoring because routine commands (`sudo`, `sshd`, `ls`) read it constantly and flood the logs.
   - `-k <name>`: Assigns a searchable key tag for `ausearch` and Kibana.
   - `-F auid>=1000 -F auid!=4294967295`: Filters for real user login sessions (UID >= 1000) and excludes background daemons with an unset audit UID (`4294967295`).

3. Compile and load the rules into the kernel:
   ```bash
   sudo augenrules --load
   sudo systemctl restart auditd
   ```

4. Verify active rules:
   ```bash
   sudo auditctl -l
   ```

---

## 3. Querying `auditd` Events Correctly in Kibana

### Why Exact-Word Searches May Return Zero Hits
On modern Ubuntu releases, `auditd` appends an ASCII group separator (`\x1d` / `\u001D`) right after the key value, for example:
```text
key="identity_changes"\x1dARCH=x86_64
```
Filebeat extracts this into `auditd.log.key`, which Elasticsearch maps as a **`keyword`** field (exact string match, not tokenized into words). Searching for `identity_changes` without wildcards looks for an exact match and misses `"identity_changes\"\u001DARCH=x86_64"`.

### Working KQL Queries in Discover (`filebeat-*`)
In **Analytics > Discover**, always wrap `auditd.log.key` values with wildcards (`*`):
- Filter by audit key:
  ```text
  auditd.log.key: *identity_changes*
  ```
- Filter by interactive user command executions:
  ```text
  auditd.log.key: *user_commands*
  ```
- Filter failed SSH logins or `sudo` usage (Filebeat `system` module):
  ```text
  event.dataset: "system.auth" and (message: *Failed* or message: *sudo*)
  ```

> [!TIP]
> Always check the **Time Picker** in the top-right corner of Kibana. The Ubuntu Server runs in **UTC**, while your browser converts timestamps to your local timezone. Ensure the selected range covers recent activity (e.g., `Last 1 hour` or `Today`).

---

## 4. Building Saved Searches & Detection Rules in Kibana

Turn passive log collection into actionable alerting:

1. **Saved Searches:**
   - In **Discover**, filter by `event.module: "auditd"`, add columns `auditd.log.SYSCALL`, `user.name`, `process.executable`, and `auditd.log.key`, then click **Save** (e.g., `Auditd - Critical Events`).
2. **Detection Rules (Kibana Security):**
   - Navigate to **Security > Rules > Detection rules (SIEM)** and click **Create new rule**.
   - **Rule 1 — Identity File Modification:**
     - Type: *Custom query*
     - Index pattern: `filebeat-*`
     - KQL query: `auditd.log.key: *identity_changes*`
     - Severity: `High`
     - Schedule: every `1 minute` (lookback `5 minutes`).
   - **Rule 2 — SSH Brute Force:**
     - Type: *Threshold*
     - Index pattern: `filebeat-*`
     - KQL query: `event.dataset: "system.auth" and message: *"Failed password"*`
     - Threshold: group by `source.ip`, count `>= 5` within 5 minutes.

---

## 5. Taking a Clean VirtualBox Snapshot

Before onboarding additional VMs or network sensors:
1. Shut down the VM cleanly (`sudo poweroff`) or pause it.
2. In **Oracle VirtualBox**, open **Snapshots > Take** and name it `SIEM-Base-Healthy`.
3. If future experiments break Elasticsearch or Kibana, you can roll back in seconds.
