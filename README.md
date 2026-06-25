# Aidemon

**Aidemon** is a lightweight, robust, and highly configurable **AIDE (Advanced Intrusion Detection Environment) File Integrity Monitor Daemon** designed to monitor files and directories for unauthorized alterations, additions, or deletions. 

It provides automated filesystem scanning via cron jobs, rich logging reports, and simple service management controls.

---

## Key Features

* **Automated Scans**: Configure scans to run periodically using custom intervals (in either minutes or hours).
* **On-Demand Audits**: Scan the system at any time to verify integrity against the last saved baseline without modifying the database.
* **Robust Logging**: Writes clean, structured logs for parsing (CSV-friendly summary formats) alongside detailed logs of all files added, removed, or modified.
* **Pre-configuration**: Includes robust rules tailored to audit standard system directories, network configurations, system configurations, and cron schedules out-of-the-box.
* **Self-Healing Baseline**: Updates the baseline database after automated runs to ensure checks evaluate changes relative to the last verified state.

---

## Directory & File Structure

* `setup.sh`: Interactive installation script to install dependencies, copy configuration files, setup the cron jobs, and optionally build the first baseline.
* `integrity.sh`: Command-line controller to start, stop, or check the status of filesystem integrity on-demand.
* `aidemon.sh`: The core scan script containing database integrity verification, report generation, baseline updates, and logging logic.
* `aide.conf`: The configuration file containing the rule sets defining monitored directories and hash levels.

---

## Installation & Setup

### Prerequisites
* Operating System: Linux (CentOS/RHEL/Ubuntu/Debian)
* Root privileges are required for setup and service control.

### Step-by-Step Setup

1. **Clone the repository**:
   ```bash
   git clone <repository_url>
   cd Aidemon
   ```

2. **Run the Installer**:
   Give executable permissions to `setup.sh` and run it:
   ```bash
   chmod +x setup.sh
   sudo ./setup.sh
   ```

3. **Follow the interactive prompts**:
   * Select scan intervals (in **Minutes** or **Hours**).
   * Specify the interval duration.
   * Choose whether to initialize and capture the first baseline database snapshot immediately.

Once finished, Aidemon will copy `aidemon.sh` and `aide.conf` to `/var/lib/aide/` and `/etc/`, and register the daemon task.

---

## Usage

Use the control script `integrity.sh` to manage the daemon:

### 1. Start the Automated Daemon
Starts the automated background scanner task. You will be prompted to select the interval unit and duration.
```bash
sudo ./integrity.sh start
```

### 2. Stop the Automated Daemon
Removes the automated background task from the system crontab.
```bash
sudo ./integrity.sh stop
```

### 3. Run an On-Demand Scan
Scans the system files against the existing baseline database. It outputs a complete differences report directly to the console. **Note: This will not alter or update your current baseline.**
```bash
sudo ./integrity.sh check
```

---

## Logging & Reports

Aidemon outputs logs to `/var/log/aide/`:

### Summary Log (`/var/log/aide/aidemon.log`)
A structured, comma-separated format summarizing the status of each scan:
```
Date-time, Server IP, Status, Total Files, Added Files, Removed Files, Changed Files, Event-ID
```
*Example (Differences found):*
```
2026-06-25 17:48:56, 192.168.1.50, Differences found, 1420, 2, 0, 1, integrity_monitor1
```
*Example (No differences found):*
```
2026-06-25 18:00:01, 192.168.1.50, Differences not found, integrity_monitor2
```

### Detailed Log (`/var/log/aide/detailed_logs.txt`)
Contains full AIDE report details outlining exact filenames, metadata changes (permissions, owners, timestamps), and hash alterations for deeper audits.

---

## Customization

To edit which directories and files are monitored:
1. Open the configuration file `/etc/aide.conf` (or the repository local `aide.conf`).
2. Add rules using the AIDE format:
   ```
   # Monitor /var/www/html closely
   /var/www/html/   CONTENT_EX
   
   # Ignore volatile cache folders
   !/var/www/html/cache/
   ```
3. Update the active baseline database:
   ```bash
   sudo /var/lib/aide/aidemon.sh
   ```
