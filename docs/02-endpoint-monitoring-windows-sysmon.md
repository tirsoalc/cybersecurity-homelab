# 02 — Windows Endpoint Monitoring with Sysmon

This guide covers onboarding a **Windows VM (Target / Endpoint)** on the `10.0.2.0/24` lab network and shipping high-fidelity endpoint telemetry using **Sysmon (System Monitor)** and **Winlogbeat** to the **Ubuntu Server SIEM**.

---

## 1. Why Sysmon & Winlogbeat Are Needed

- **Limitations of Default Windows Event Logs:** Standard Windows logging captures basic authentication and service events, but **omits full process command lines**, binary file hashes, per-process outbound network connections, and granular registry modifications unless heavily tuned via GPO.
- **Sysmon (Microsoft Sysinternals):** Installs as a system service and kernel driver that logs deep endpoint activity to `Microsoft-Windows-Sysmon/Operational`. Key Event IDs:
  - **Event ID 1:** Process creation (full `CommandLine`, `ParentImage`, user context, and SHA256/MD5 hashes).
  - **Event ID 3:** Network connection (which executable connected to which IP/port).
  - **Event ID 11:** File creation (useful for detecting droppers in `AppData` or `Temp`).
  - **Event IDs 12/13/14:** Registry key/value creation and modification (persistence via `Run`/`RunOnce`).
  - **Event ID 22:** DNS queries per process (essential for detecting C2 beacons and DNS tunneling).
- **Winlogbeat:** Elastic's Windows Event Log shipper. It reads Sysmon along with `Security`, `System`, and `Application` channels, maps fields to **ECS**, and forwards events to Elasticsearch.

---

## 2. Network & Firewall Preparation (Ubuntu Server SIEM)

By default, UFW on the Ubuntu Server ([siem-bootstrap.sh](../ubuntu-server/tools/siem-bootstrap.sh)) denies all incoming traffic except `22/tcp`, `5601/tcp`, and `1514/udp`.

### Scope of Changes
- Bind Elasticsearch to listen on the NAT Network interface (`10.0.2.x`).
- Allow `9200/tcp` in UFW **exclusively from `10.0.2.0/24`**.

### Step-by-Step Instructions

1. **Verify Elasticsearch bind address:**
   Edit `/etc/elasticsearch/elasticsearch.yml` on the Ubuntu Server:
   ```yaml
   network.host: 0.0.0.0
   ```
   Restart if modified:
   ```bash
   sudo systemctl restart elasticsearch
   ```

2. **Restrict `9200/tcp` to the lab NAT subnet in UFW:**
   > **Why restrict by subnet?** Keeps Elasticsearch unreachable from untrusted networks while allowing lab endpoints in `10.0.2.0/24` to ship logs.
   ```bash
   sudo ufw allow from 10.0.2.0/24 to any port 9200 proto tcp
   sudo ufw status verbose
   ```

3. **Confirm the Ubuntu Server's NAT IP (`enp0s3`):**
   ```bash
   ip -4 -br addr show enp0s3
   ```
   *(Example: `10.0.2.3`)*. Use this IP in the Windows configuration below.

---

## 3. Windows VM Setup (Endpoint)

### Step 1: VirtualBox Network Configuration
1. Attach **Adapter 1** of the Windows VM to **NAT Network** (`10.0.2.0/24`).
2. Test connectivity from PowerShell on Windows:
   ```powershell
   Test-NetConnection 10.0.2.3 -Port 9200
   ```
   *(Replace `10.0.2.3` with your Ubuntu Server's `enp0s3` IP. `TcpTestSucceeded` must be `True`.)*

### Step 2: Install & Configure Sysmon
Running Sysmon without a configuration generates excessive noise or misses key detections. Use a community baseline such as **SwiftOnSecurity/sysmon-config** or **olafhartong/sysmon-modular**.

1. Download **Sysmon** (Microsoft Sysinternals) and `sysmonconfig-export.xml` into `C:\Tools\Sysmon\`.
2. Open **PowerShell as Administrator** and install Sysmon:
   ```powershell
   cd C:\Tools\Sysmon
   .\Sysmon64.exe -accepteula -i sysmonconfig-export.xml
   ```
3. Verify the service is running and logging events:
   ```powershell
   Get-Service Sysmon64
   Get-WinEvent -LogName "Microsoft-Windows-Sysmon/Operational" -MaxEvents 5
   ```

### Step 3: Install & Configure Winlogbeat
1. Download **Winlogbeat** (matching your Elasticsearch/Kibana major version) and extract it to `C:\Program Files\Winlogbeat\`.
2. Edit `C:\Program Files\Winlogbeat\winlogbeat.yml`:
   ```yaml
   winlogbeat.event_logs:
     - name: Application
       ignore_older: 72h
     - name: System
     - name: Security
       processors:
         - drop_event.when.not.or:
             - equals.winlog.event_id: "4624" # Successful logon
             - equals.winlog.event_id: "4625" # Failed logon
             - equals.winlog.event_id: "4688" # Process creation
             - equals.winlog.event_id: "4720" # User account created
     - name: Microsoft-Windows-Sysmon/Operational

   output.elasticsearch:
     hosts: ["https://10.0.2.3:9200"]
     username: "elastic"
     password: "<YOUR_ELASTIC_PASSWORD>"
     ssl.verification_mode: "none" # Required for self-signed lab certs

   setup.kibana:
     host: "http://10.0.2.3:5601"
   ```
   > **Why filter the `Security` channel?** Windows Security logs are extremely noisy. Keeping only high-value Event IDs preserves RAM/disk on your SIEM without losing authentication and account-change visibility.

3. In **PowerShell as Administrator**, register the service, validate configuration, load index templates/dashboards, and start Winlogbeat:
   ```powershell
   cd "C:\Program Files\Winlogbeat"
   .\install-service-winlogbeat.ps1
   .\winlogbeat.exe test config -c .\winlogbeat.yml
   .\winlogbeat.exe test output -c .\winlogbeat.yml
   .\winlogbeat.exe setup -e
   Start-Service winlogbeat
   ```

---

## 4. Verification in Kibana

1. Open Kibana (`http://192.168.56.102:5601`) > **Analytics > Discover**.
2. Select the **`winlogbeat-*`** Data View.
3. Run a test command on Windows (e.g., open `cmd.exe` and run `whoami` or `ping 10.0.2.3`).
4. Search in Kibana with KQL:
   ```text
   event.code: "1" and process.name: "whoami.exe"
   ```
   Confirm the Sysmon event appears with full command line, parent process (`cmd.exe`), and user metadata.
