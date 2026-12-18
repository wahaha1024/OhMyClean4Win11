# 🧹 OhMyClean4Win11

**A tested, reversible Windows 11 debloat checklist & automation Skill.**

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Platform: Windows 11](https://img.shields.io/badge/Platform-Windows%2011-0078D6)](#)
[![PowerShell 5.1](https://img.shields.io/badge/PowerShell-5.1-5391FE)](#)

[中文](README.md) | English

## What is it?

OhMyClean4Win11 packages a set of Windows 11 debloat tweaks that were **executed and verified on a real Windows 11 Pro 24H2 (26100.10253) machine on 2026-12-18**:

- **Default (checked, tested):** ReviOS Playbook 26.10 guide, Win11Debloat 2026.12.09 with 27 custom tweaks, removal of 6 provisioned apps, disabling/removing 29 Windows optional features, 14 privacy registry values (location is left enabled by default), cache cleanup, Windows Update service control, post-reboot DISM component cleanup.
- **Fine-grained opt-out (`-Exclude <id>`):** keep specific default items on developer/laptop machines (`wsl-hyperv`, `camera`, `print-pdf`, `windows-update`, `cache`).
- **Optional (`-Include <id>`, not run by default):** `edge`, `onedrive`, `winre`, `old-drivers`, `winsxs-reset-base`, `services`, `smartscreen`, `notification-suggestions`, `uwp-extra`, `disable-updates`.
- **Safety:** creates a system restore point and desktop backup folder before changes, writes logs to `%LOCALAPPDATA%\OhMyClean4Win11\Logs\`, supports `-WhatIf` dry-run and `-Json` verification output, never reboots, and never touches Windows Hello / fingerprint components or personal apps.
- **Dual form:** a Claude Code Skill (`SKILL.md`) plus standalone Windows PowerShell 5.1 scripts (`scripts/Invoke-OhMyClean4Win11.ps1`, `scripts/Test-OhMyClean4Win11.ps1`).

## Measured results (2026-12-18)

| Metric | Before | After |
|---|---:|---:|
| Free RAM (after reboot) | 3.87 GB | **6.74 GB** |
| Processes (after reboot) | 274 | **234** |
| C: free space | 25.38 GB | **25.94 GB** |

## Quick start

```powershell
# Dry run (prints the plan, changes nothing)
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Invoke-OhMyClean4Win11.ps1 -Default -WithWin11Debloat -WhatIf

# Apply defaults + Win11Debloat custom config
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Invoke-OhMyClean4Win11.ps1 -Default -WithWin11Debloat

# Developer-friendly: keep WSL/Hyper-V and Windows Update
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Invoke-OhMyClean4Win11.ps1 -Default -WithWin11Debloat -Exclude wsl-hyperv,windows-update

# Verify (read-only; add -WithoutWin11Debloat if Win11Debloat was skipped, or -Json for automation)
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Test-OhMyClean4Win11.ps1

# Post-reboot cleanup
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Invoke-OhMyClean4Win11.ps1 -PostReboot
```

Or install as a Claude Code skill:

```bash
git clone https://github.com/wahaha1024/OhMyClean4Win11.git ~/.claude/skills/OhMyClean4Win11
```

## Documentation

- [Default checklist (Chinese)](references/default-checklist.md)
- [Optional checklist (Chinese)](references/optional-checklist.md)
- [ReviOS Playbook guide (Chinese)](references/revios-guide.md)
- [Safety & rollback (Chinese)](references/safety.md)

## Credits & License

Built on ideas and tools from [ReviOS Playbook](https://github.com/meetrevision/playbook), [AME Wizard](https://ameliorated.io/), [Raphire/Win11Debloat](https://github.com/Raphire/Win11Debloat) and [tiny11builder](https://github.com/ntdevlabs/tiny11builder).

MIT License © 2026 wahaha1024. Use at your own risk; keep a restore point and backups.
