---
name: OhMyClean4Win11
description: 安全、可回滚地精简 Windows 11（Build ≥ 22000）：提供实测验证的默认清理清单（6 个预置应用、29 个可选功能、14 条隐私注册表、缓存、更新服务；定位保持开启）与可选项（-Include）、默认项反选（-Exclude），可联动 ReviOS Playbook 与 Win11Debloat 27 项 tweak；内置 -WhatIf 干跑、系统还原点、备份目录、日志与只读验收（支持 -Json）。Use when the user asks to 精简/清理/加速 Windows 11、关闭遥测/Copilot/小组件/广告、检查 Win11 精简状态、debloat Windows 11，或复用 OhMyClean4Win11 / ReviOS / Win11Debloat 清单。Do NOT use for Windows 10、磁盘误删恢复或杀毒排障。
license: MIT
---

# OhMyClean4Win11

把 Windows 11 上实测过的精简手段整理成「默认勾选（已执行验证）+ 可选（未默认执行）」两部分，可安全复用到其他 Windows 11 设备。

## 何时使用

- 用户想精简 / 清理 / 加速 Windows 11，关闭遥测、建议、Copilot、小组件、广告等。
- 用户提到 OhMyClean4Win11、ReviOS、Win11Debloat、tiny11 风格精简。
- 用户要检查某台 Windows 11 是否已经精简到位（用验收脚本）。

适用范围：Windows 11（Build ≥ 22000），需要管理员 PowerShell 5.1。脚本不会自动重启。

## 文件

| 路径 | 用途 |
|---|---|
| `scripts/Invoke-OhMyClean4Win11.ps1` | 主脚本：默认项（`-Default`）、默认项反选（`-Exclude`）、可选项（`-Include`）、重启后收尾（`-PostReboot`）、联动 Win11Debloat（`-WithWin11Debloat`） |
| `scripts/Test-OhMyClean4Win11.ps1` | 只读验收脚本：注册表 / 应用 / 功能 / 服务 / Windows Hello 指纹 / 安全软件 / 待重启 / 磁盘（支持 `-Json`、`-WithoutWin11Debloat`、`-Exclude`） |
| `scripts/win11debloat-config.json` | Win11Debloat 2026.12.09 自定义配置（27 项 tweak，无 App 移除） |
| `references/default-checklist.md` | 默认项逐项：作用、实测证据、回滚 |
| `references/optional-checklist.md` | 可选项逐项：收益、风险、命令、是否需重启 |
| `references/revios-guide.md` | AME Wizard + ReviOS Playbook 26.10 手动指南 |
| `references/safety.md` | 保护项、还原点/备份/日志、回滚步骤 |

## 安全红线（必须遵守）

1. **先备份再改动**：脚本自动建系统还原点（`Before_OhMyClean_<日期>`）与桌面备份目录；不要用 `-SkipRestorePoint`，除非用户明确要求。
2. **不触碰 Windows Hello / 指纹**：`WbioSrvc`、`NgcSvc`、`NgcCtnrSvc`、`KeyIso`、`VaultSvc`、`SamSs`、`WinBioDatabase`、Biometric 设备。验收时必须全部正常。
3. **默认保留**：定位（位置服务，保持开启）、Edge、OneDrive、Microsoft Store、Photos、Windows Terminal、Notepad、Calculator、Paint、ScreenSketch、DesktopAppInstaller、中文输入法/语言包、蓝牙（`bthserv`）；不碰任何用户个人应用。
4. **不自动重启**；功能载荷移除在重启后完成，DISM 组件清理用 `-PostReboot`。
5. **不默认关 Defender**：若巡检未检测到第三方杀软，**禁止主动建议**应用 ReviOS Playbook（其会停用 Defender）。
6. **强制干跑门禁**：未获得用户明确确认前，严禁跳过 `-WhatIf` 直接修改系统。`-WhatIf` 只打印计划，不改注册表/不建还原点/不改服务。
7. 不把密钥、个人路径或隐私信息写进日志或提交到公开仓库。

## 工作流

### 0. 巡检（只读）

```powershell
# 人类可读输出
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Test-OhMyClean4Win11.ps1

# AI Agent 结构化输出（推荐）
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Test-OhMyClean4Win11.ps1 -Json
```

巡检会检查系统 Build、管理员权限、安全软件（`hasThirdPartyAV`）、挂起重启（`pendingReboot`）、指纹/Hello 服务状态与当前精简进度。

### 1. 选择精简范围（执行前向用户确认）

- **默认项（已勾选，推荐）**：直接 `-Default`。共 29 个功能、6 个系统应用、14 条隐私注册表、3 处缓存、3 个更新服务（定位保持默认开启）；另可加 `-WithWin11Debloat` 跑 27 项 tweak。
- **高影响默认项前置确认（重要）**：在正式执行 `-Default` 前，AI 必须向用户确认是否需要保留以下 4 类常用功能；如需要保留，通过 `-Exclude` 精细反选：

| `-Exclude` ID | 默认行为 | 反选后保留 |
|---|---|---|
| `wsl-hyperv` | 关闭并移除 WSL / Hyper-V / VirtualMachinePlatform / 容器（13 项） | 开发者使用 WSL2 / Docker / 虚拟机时必选 |
| `camera` | 移除 `Microsoft.WindowsCamera` | 笔记本有摄像头/视频会议需求时 |
| `print-pdf` | 关闭 Print to PDF / XPS（2 项） | 需要「打印为 PDF」时 |
| `windows-update` | 禁用 `wuauserv` / `UsoSvc` / `DoSvc` | 需要继续接收系统更新时（等价于 `-KeepWindowsUpdate`） |
| `cache` | 清理 3 处 Temp/WU 缓存 | 不想动临时目录时 |

- **可选项（未默认执行）**：用 `-Include <id>` 显式勾选，见下表。

| ID | 内容 | 建议 |
|---|---|---|
| `edge` | 移除 Microsoft Edge（经 Win11Debloat `-ForceRemoveEdge`） | 确认不需要 Edge / IE 兼容时 |
| `onedrive` | 卸载 OneDrive 并清理残留 | 确认云端已备份时 |
| `winre` | `reagentc /disable` 禁用恢复环境 | 主力机不建议 |
| `old-drivers` | 列出旧驱动到备份目录（只读，不删） | 人工确认后再 `pnputil /delete-driver` |
| `winsxs-reset-base` | 重启后 DISM `StartComponentCleanup /ResetBase` | 确认不需要卸载更新时 |
| `services` | 禁用 SysMain、WSearch、TermService/SessionEnv/UmRdpService、PushToInstall、RemoteRegistry、MapsBroker、RetailDemo | 需要远程桌面/快速搜索时不选 |
| `smartscreen` | 关闭 SmartScreen 策略 | 有替代防护时 |
| `notification-suggestions` | 关闭通知/建议（`ContentDeliveryManager` 等） | 按需 |
| `uwp-extra` | 移除更多系统 UWP（天气/新闻/地图/游戏等） | 按需；Office 组件、Photos、ScreenSketch 保留 |
| `disable-updates` | 显式禁用 Windows 更新服务 | 默认已含；`-KeepWindowsUpdate` 可反选 |

**不建议**同时运行 WinUtil / Sophia Script / Optimizer 全量脚本（与已做项重叠、可能误伤）；详见 `references/optional-checklist.md`。

### 2. 干跑 → 正式执行

```powershell
# 干跑：只打印计划
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Invoke-OhMyClean4Win11.ps1 -Default -WhatIf

# 正式执行默认项 + Win11Debloat 27 项 tweak
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Invoke-OhMyClean4Win11.ps1 -Default -WithWin11Debloat

# 开发者常用：保留 WSL/Hyper-V 与系统更新
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Invoke-OhMyClean4Win11.ps1 -Default -WithWin11Debloat -Exclude wsl-hyperv,windows-update

# 追加可选项（示例：禁用额外服务 + 只列旧驱动）
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Invoke-OhMyClean4Win11.ps1 -Include services,old-drivers
```

常用参数：

| 参数 | 说明 |
|---|---|
| `-Default` | 应用默认项 |
| `-Exclude <ids>` | 从默认项反选保留的模块：`wsl-hyperv`、`camera`、`print-pdf`、`windows-update`、`cache` |
| `-Include <ids>` | 逗号分隔的可选项 ID |
| `-WithWin11Debloat` | 调用 Win11Debloat + `win11debloat-config.json`（自动探测本地 `Win11Debloat.ps1`，找不到会尝试下载 2026.12.09 到 `%TEMP%\OhMyClean4Win11-deps`） |
| `-Win11DebloatPath <路径>` | 手动指定 `Win11Debloat.ps1` 或所在目录 |
| `-PostReboot` | 重启后执行 `DISM /Online /Cleanup-Image /StartComponentCleanup`；配合 `-Include winsxs-reset-base` 加 `/ResetBase` |
| `-KeepWindowsUpdate` | 默认项中不禁用 `wuauserv`/`UsoSvc`/`DoSvc` |
| `-BackupDir <目录>` | 自定义备份目录（默认桌面 `OhMyClean_Backup_<时间>`） |
| `-SkipRestorePoint` | 跳过还原点（不推荐） |
| `-LogPath <文件>` | 自定义日志（默认 `%LOCALAPPDATA%\OhMyClean4Win11\Logs\`） |
| `-WhatIf` | 干跑，只打印计划 |

### 3. 验收

```powershell
# 完整验收（默认项 + Win11Debloat）
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Test-OhMyClean4Win11.ps1

# 仅执行了 -Default 且反选了部分默认项时
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Test-OhMyClean4Win11.ps1 -WithoutWin11Debloat -Exclude wsl-hyperv,camera
```

退出码 0 表示无 FAIL。应在重启前后各跑一次，确认：
- 注册表 25 项检查（9 项 Win11Debloat 验证键 + 14 项隐私键 + 2 项定位保持开启检查）全部 PASS（`BackgroundAppGlobalToggle` 允许 WARN；未跑 Win11Debloat 时加 `-WithoutWin11Debloat`）；
- 目标移除应用不存在；保留应用/Edge/OneDrive/Store 存在；
- 目标可选功能没有 Enabled；
- Windows Hello/指纹服务与设备正常；
- 是否存在挂起重启。

### 4. 重启后收尾

若验收或日志提示 `CBS RebootPending`，请重启 Windows，然后：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Invoke-OhMyClean4Win11.ps1 -PostReboot
```

> [!NOTE]
> **重启后复核更新服务（实测 26100.6899）**：重启后 Windows 可能把 `wuauserv` / `UsoSvc` / `DoSvc` 的启动类型恢复为默认（Manual / Automatic / Manual）。需要保持禁用时，重启后再次禁用：`wuauserv`、`UsoSvc` 用 `Set-Service -StartupType Disabled`；`DoSvc` 的 `Set-Service` 可能被拒绝访问，改写注册表 `HKLM\SYSTEM\CurrentControlSet\Services\DoSvc\Start = 4`（DWord）。详见 `references/default-checklist.md` C5。

### 5. ReviOS Playbook（可选前置步骤）

ReviOS 只能通过 AME Wizard 图形界面手动应用（默认勾选，但不自动执行）。需要时按 `references/revios-guide.md` 操作：下载 `AME Beta.exe` 与 `Revi-PB-26.10.apbx` → 应用 → 重启 → 验收（`HKLM\SOFTWARE\Revision\Revision Tool` 存在等）。注意：不要点 `Keep mine` 按钮（会导致向导崩溃）。

### 6. 回滚

- 系统还原：`rstrui.exe` → 选择 `Before_OhMyClean_<日期>` 或 `Before_ReviOS_Debloat` 等。
- 区域回滚：备份目录 `.reg`、`services_before.csv`、`features_before.csv`；功能用 `Enable-WindowsOptionalFeature -Online -FeatureName <名>`。
- 详细步骤与保护项清单见 `references/safety.md`。

## 本仓库来源

本技能整理自 2026-12-18 的 Windows 11 专业版 24H2（26100.10253）实测：ReviOS Playbook 26.10 → Win11Debloat 2026.12.09（27 项自定义 tweak）→ tiny11 风格不重启批次。实测数据与逐项验证见 `references/default-checklist.md`。
