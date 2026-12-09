# THE CAGE — Automated GitHub Backup & Storage Guide

## Overview
THE CAGE uses a local Git repository (`main`) paired with a private GitHub repository (`edukulladeekshith-glitch/THE-CAGE`) and a Windows Task Scheduler job (`THE-CAGE-AutoBackup`) that checks for changes every **5 minutes** and starts automatically at **Windows logon**.

> **Storage Note:** GitHub acts as your remote backup, while Git still keeps your local working copy and `.git/` commit history on your local SSD. `.gitignore` keeps generated caches, exports, and logs out of Git so repository growth stays minimal.

---

## What Is Backed Up Remotely vs. Local-Only

### Backed Up to Private GitHub (`origin/main`)
- Godot project configuration: `project.godot`
- Game scenes & scripts: `Game/**/*.tscn`, `Game/**/*.gd`, `Game/**/*.gd.uid`
- Shared scripts & UI: `Scripts/**`, `UI/**`
- Essential assets (when added): `Assets/**` (excluding raw temp/cache files)
- Documentation & repo rules: `README.md`, `Documents/**`, `.gitignore`

### Local-Only (Excluded via `.gitignore`)
- `.godot/` and `.import/` (regenerated automatically by Godot)
- `build/`, `dist/`, `export/`, `export_*` (compiled/exported builds)
- `*.tmp`, `*.bak`, `*.log`, `.user#`, `*~`, `_shader_cache/`
- `screenshots/`, `recordings/`, `*.mp4`, `*.mkv`, `*.avi`, `*.mov`
- IDE & OS clutter: `.vscode/`, `.idea/`, `.DS_Store`, `Thumbs.db`, `desktop.ini`
- Python / dependency caches: `__pycache__/`, `.venv/`, `venv/`, `node_modules/`, `.cache/`
- Secrets & local backup state: `.env`, `.env.*`, `*.pem`, `*.key`, `credentials/`, `secrets/`, `.backup/`

---

## Logs & Storage Monitoring
After each cycle, live status and disk usage are written locally (not committed to Git) to:
- `.backup/storage_report.txt` — Total folder size, `.git` size, `.godot` size, largest folders, tracked file count, last backup time/status, and size-growth alerts (`> 100 MB` project or `> 50 MB` `.git`).
- `.backup/backup.log` — Timestamped backup events, push retries, conflict alerts, and secret-scan blocks.

---

## Managing Automation (PowerShell)

- **Check task status:**
  `Get-ScheduledTask -TaskName "THE-CAGE-AutoBackup" | Get-ScheduledTaskInfo`
- **Pause automation:**
  `Disable-ScheduledTask -TaskName "THE-CAGE-AutoBackup"`
- **Resume automation:**
  `Enable-ScheduledTask -TaskName "THE-CAGE-AutoBackup"`
- **Run a backup immediately:**
  `Start-ScheduledTask -TaskName "THE-CAGE-AutoBackup"`
- **Remove automation permanently:**
  `Unregister-ScheduledTask -TaskName "THE-CAGE-AutoBackup" -Confirm:$false`
