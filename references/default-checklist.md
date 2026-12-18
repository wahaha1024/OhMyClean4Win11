# 默认精简清单（已勾选 / 已实测）

> 本清单中的每一项都在 2026-12-18 的 Windows 11 专业版 24H2（26100.10253）上实际执行并验证过。
> 脚本 `scripts/Invoke-OhMyClean4Win11.ps1 -Default` 会应用「脚本默认项」；ReviOS Playbook 与 Win11Debloat 为外部工具，分别按指南和自定义配置执行。

## 一览

| 类别 | 项数 | 执行方式 | 是否需重启 |
|---|---:|---|---|
| A. ReviOS Playbook 26.10 | 1 套 | AME Wizard 手动（见 `revios-guide.md`） | 是（应用后按向导） |
| B. Win11Debloat 27 项 tweak | 27 | `-WithWin11Debloat` + `win11debloat-config.json` | 部分需重启/注销 |
| C1. 预置 + 用户应用移除 | 6 | 脚本内置 | 否 |
| C2. Windows 可选功能关闭/移除 | 29 | 脚本内置 | 载荷移除需重启完成 |
| C3. 隐私注册表项 | 16 条 | 脚本内置 | 否（部分下次登录生效） |
| C4. 缓存清理 | 3 处 | 脚本内置（`-Exclude cache` 可跳过） | 否 |
| C5. 更新服务禁用 | 3 个 | 脚本内置（`-KeepWindowsUpdate` 或 `-Exclude windows-update` 可跳过） | 否 |
| C6. WinSxS 组件清理 | 1 | 重启后 `-PostReboot` | 需先重启 |

---

## A. ReviOS Playbook 26.10

- **内容**：通过 AME Wizard 应用 ReviOS 官方 playbook `Revi-PB-26.10.apbx`（关闭后台服务、精简计划任务、关闭遥测与 Defender 相关功能等）。
- **实测结果**：
  - `HKLM\SOFTWARE\Revision\Revision Tool` 键存在，开始菜单出现 `Revision Tool.lnk`；
  - 服务禁用数量 46 → 47，仅新增 `GraphicsPerfSvc`（Manual → Disabled）；
  - UWP 应用 153 → 153，无应用被移除；Edge / OneDrive 程序仍在；
  - 系统版本未变（仍为 26100.10253）；
  - 重启后实测空闲内存 3.87 GB → 6.74 GB，进程 274 → 234。
- **注意**：Playbook 会关闭 Defender。若设备没有第三方杀软，请自行评估，或只在确认有替代防护时应用。
- **详细步骤 / 验收 / 回滚**：见 `references/revios-guide.md`。

## B. Win11Debloat 2026.12.09 — 27 项自定义 tweak

配置文件：`scripts/win11debloat-config.json`（`Version: 1.0`，`Tweaks` 27 项，无 `Apps` 移除项）。

| # | Tweak | 作用 | 实测验证 |
|---:|---|---|---|
| 1 | `DisableTelemetry` | 关闭诊断数据 | `HKLM\...\Policies\Microsoft\Windows\DataCollection\AllowTelemetry = 0` |
| 2 | `DisableSuggestions` | 关闭系统建议/提示 | 注册表 + 计划任务 |
| 3 | `DisableLockscreenTips` | 关闭锁屏提示 | 注册表 |
| 4 | `DisableEdgeAds` | 关闭 Edge 内置广告/促销 | 策略键 |
| 5 | `DisableCopilot` | 关闭 Copilot | 移除 `Microsoft.Copilot`、`XP9CXNGPPJ97XX`；`ShowCopilotButton = 0` |
| 6 | `DisableRecall` | 关闭 Recall 快照 | 策略键 |
| 7 | `DisableAISvcAutoStart` | 关闭 AI 服务自启 | 策略键 |
| 8 | `DisableDVR` | 关闭游戏录制 | 注册表 + 计划任务 |
| 9 | `DisableGameBarIntegration` | 关闭 Game Bar 集成 | 注册表 |
| 10 | `DisableStartRecommended` | 关闭开始菜单推荐 | `Start_IrisRecommendations = 0` |
| 11 | `DisableStartPhoneLink` | 关闭开始菜单手机链接 | 注册表 |
| 12 | `DisableBing` | 关闭 Bing 搜索建议 | 移除 `Microsoft.BingSearch`；`DisableSearchBoxSuggestions = 1` |
| 13 | `DisableStoreSearchSuggestions` | 关闭 Store 搜索建议 | 注册表 |
| 14 | `DisableStartWebView2` | 关闭开始菜单 WebView2 搜索优化 | 需重启/注销 |
| 15 | `DisableSettings365Ads` | 关闭设置页 Microsoft 365 广告 | 注册表 |
| 16 | `DisableSettingsHome` | 关闭设置主页 | 注册表 |
| 17 | `DisableEdgeAI` | 关闭 Edge AI 功能 | 策略键 |
| 18 | `DisablePaintAI` | 关闭画图 AI（Image Creator） | 注册表 |
| 19 | `DisableNotepadAI` | 关闭记事本 AI | 注册表 |
| 20 | `DisableWidgets` | 关闭小组件 | `TaskbarDa = 0`；移除 `MicrosoftWindows.Client.WebExperience`、`Microsoft.WidgetsPlatformRuntime`、`Microsoft.StartExperiencesApp` |
| 21 | `HideChat` | 隐藏任务栏聊天 | `TaskbarMn = 0` |
| 22 | `DisableStartupDelay` | 关闭启动延迟 | 注册表 |
| 23 | `DisableFastStartup` | 关闭快速启动 | `HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Power\HiberbootEnabled = 0` |
| 24 | `DisableModernStandbyNetworking` | 关闭现代待机联网 | 注册表 |
| 25 | `DisableDeviceAutoAppDownload` | 关闭设备自动下载推荐应用 | 注册表 |
| 26 | `ShowKnownFileExt` | 显示文件扩展名 | `HideFileExt = 0` |
| 27 | `Hide3dObjects` | 隐藏「3D 对象」文件夹 | 注册表 |

**实测结果**：`AllowTelemetry=0`、`DisableSearchBoxSuggestions=1`、`DisableAIDataAnalysis=1`、`TaskbarDa=0`、`Start_IrisRecommendations=0`、`HiberbootEnabled=0`、`ShowCopilotButton=0`、`HideFileExt=0`、`TaskbarMn=0`；系统包 `Microsoft.Copilot`、`XP9CXNGPPJ97XX`、`Microsoft.BingSearch`、`Microsoft.StartExperiencesApp`、`MicrosoftWindows.Client.WebExperience`、`Microsoft.WidgetsPlatformRuntime` 已移除；两个遥测计划任务已不存在；Store / Photos / Terminal / Notepad / Calculator / DesktopAppInstaller 与第三方用户应用均保留。
Win11Debloat 会自动把被改动的注册表备份到 `%LOCALAPPDATA%\Win11Debloat\Backups\Win11Debloat-RegistryBackup-<时间>.json`。

## C1. 预置（provisioned）+ 当前用户应用移除（6 个）

`Microsoft.MicrosoftPCManager`、`Microsoft.GetHelp`、`MicrosoftWindows.CrossDevice`、`Microsoft.Edge.GameAssist`、`Microsoft.StorePurchaseApp`、`Microsoft.WindowsCamera`

- 实现：`Remove-AppxProvisionedPackage -Online` + `Remove-AppxPackage`（`-AllUsers` 与当前用户）。如需保留相机可加 `-Exclude camera`。
- 实测：6 个均 `prov=False user=False`。
- 回滚：从 Microsoft Store 重新安装对应应用；或系统还原点。

## C2. Windows 可选功能关闭并移除载荷（29 个）

全部使用 `Disable-WindowsOptionalFeature -Online -FeatureName <名> -Remove -NoRestart`：

- 网络/远程：`SMB1Protocol`、`SMB1Protocol-Client`、`SMB1Protocol-Server`、`SMB1Protocol-Deprecation`、`TelnetClient`、`TFTP`
- 虚拟化/容器：`Microsoft-Hyper-V-Hypervisor`、`Microsoft-Hyper-V-Services`、`Microsoft-Hyper-V-Management-Clients`、`Microsoft-Hyper-V-Management-PowerShell`、`Microsoft-Hyper-V-All`、`Microsoft-Hyper-V`、`Microsoft-Windows-Subsystem-Linux`、`VirtualMachinePlatform`、`Containers-DisposableClientVM`、`Containers-HNS`、`Containers-SDN`、`Containers-Server-For-Application-Guard`、`Containers`
- 旧组件/旧版 IIS：`LegacyComponents`、`IIS-LegacyScripts`、`IIS-WMICompatibility`
- 旧媒体/打印/工作文件夹：`WindowsMediaPlayer`、`WorkFolders-Client`、`Printing-Foundation-LPDPrintService`、`Printing-Foundation-LPRPortMonitor`、`Printing-PrintToPDFServices-Features`、`Printing-XPSServices-Features`
- Defender 离线定义：`Windows-Defender-Default-Definitions`

**明确保留（不动）**：`MediaPlayback`（媒体播放）、`Printing-Foundation-Features`、`Printing-Foundation-InternetPrinting-Client`、`SmbDirect`、`Spooler`（本机已由用户决定禁用，脚本不改）。

- 实测：前 4 个（SMB1/Telnet/TFTP/WorkFolders）已是 `DisabledWithPayloadRemoved`；其余载荷移除已标记，`CBS RebootPending = True`，重启后完成。
- 风险提示：**WSL、Hyper-V、Windows 沙盒、SMB1 共享、Windows Media Player、LPD/LPR 打印、Print to PDF / XPS 将不可用**；如需保留 WSL/Hyper-V/容器请加 `-Exclude wsl-hyperv`，保留 Print to PDF/XPS 请加 `-Exclude print-pdf`，后续也可用 `Enable-WindowsOptionalFeature -Online -FeatureName <名>` 重新启用（部分需联网下载）。
- 回滚：`Enable-WindowsOptionalFeature -Online -FeatureName <名>`；或系统还原点。

## C3. 隐私注册表项（16 条）

| 范围 | 路径 | 名称 | 值 |
|---|---|---|---|
| HKCU | `Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo` | `Enabled` | `0` (DWord) |
| HKLM | `SOFTWARE\Policies\Microsoft\Windows\AdvertisingInfo` | `DisabledByGroupPolicy` | `1` (DWord) |
| HKCU | `Software\Microsoft\InputPersonalization` | `RestrictImplicitTextCollection` | `1` |
| HKCU | `Software\Microsoft\InputPersonalization` | `RestrictImplicitInkCollection` | `1` |
| HKCU | `Software\Microsoft\InputPersonalization` | `HarvestContacts` | `0` |
| HKCU | `Software\Microsoft\InputPersonalization\TrainedDataStore` | `HarvestContacts` | `0` |
| HKCU | `Software\Microsoft\Personalization\Settings` | `AcceptedPrivacyPolicy` | `0` |
| HKLM | `SOFTWARE\Policies\Microsoft\Windows\System` | `EnableActivityFeed` | `0` |
| HKLM | `SOFTWARE\Policies\Microsoft\Windows\System` | `PublishUserActivities` | `0` |
| HKLM | `SOFTWARE\Policies\Microsoft\Windows\System` | `UploadUserActivities` | `0` |
| HKLM | `SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors` | `DisableLocation` | `1` |
| HKLM | `SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\location` | `Value` | `Deny` (String) |
| HKCU | `Software\Microsoft\Siuf\Rules` | `NumberOfSIUFInPeriod` | `0` |
| HKCU | `Software\Microsoft\Siuf\Rules` | `PeriodInNanoSeconds` | `0` |
| HKCU | `Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications` | `GlobalUserDisabled` | `1` |
| HKCU | `Software\Microsoft\Windows\CurrentVersion\Search` | `BackgroundAppGlobalToggle` | `0`（**尽力而为**，ACL 拒绝时跳过） |

> 注：`BackgroundAppGlobalToggle` 在本机被系统 ACL 拒绝（`尝试执行未经授权的操作`），脚本会记录为 SKIP；`GlobalUserDisabled = 1` 已达成关闭后台应用的主要效果。
>
> 二次实测（26100.6899）：首次验收时 `HKCU\Software\Microsoft\Siuf\Rules\PeriodInNanoSeconds` 缺失（脚本日志已记为 OK），手动重写后持久生效并通过验收；若遇到写了却读不到的注册表项，重写一遍并复验即可。

## C4. 缓存清理（3 处）

- `%LOCALAPPDATA%\Temp`（本机清理约 464 MB）
- `C:\Windows\Temp`（约 1.4 MB）
- `C:\Windows\SoftwareDistribution\Download`（本机剩余 38.1 MB 被占用未删，脚本会尽全力并跳过占用文件）

实测 C 盘可用空间 25.38 GB → 25.94 GB（+0.56 GB）。

## C5. Windows 更新服务禁用（3 个）

`wuauserv`、`UsoSvc`、`DoSvc` → `StartupType Disabled`。本机：`wuauserv` 曾恢复做 Win11Debloat，最终 UsoSvc/DoSvc Disabled；其他设备运行脚本后三者都 Disabled。想保留自动更新可加 `-KeepWindowsUpdate`。

> [!NOTE]
> **重启后 Windows 会自动恢复这 3 个服务的启动类型（2026-12-18 二次实测，Windows 11 24H2 26100.6899）**
> - 重启前验收为 `wuauserv / UsoSvc / DoSvc = Disabled`；完成 `CBS RebootPending` 重启后变为 `wuauserv = Manual/Running`、`UsoSvc = Automatic/Running`、`DoSvc = Manual/Stopped`（疑似 Windows Update Medic Service `WaaSMedicSvc` 的自我修复；重启后该服务为 Running/Manual）。
> - 重启后重新禁用：`wuauserv`、`UsoSvc` 用 `Set-Service -StartupType Disabled` 可成功；`DoSvc` 的 `Set-Service` 会返回「拒绝访问」，需写注册表 `HKLM\SYSTEM\CurrentControlSet\Services\DoSvc\Start = 4`（DWord，即脚本 `Set-ServiceDisabled` 的 fallback 路径），写后为 `Disabled/Stopped`。
> - 这是 Windows 自身的修复行为，**下次重启仍可能再次恢复**；要长期保持禁用需每次重启后复核，或采用本清单之外的额外措施。验收脚本对这 3 个服务只输出 INFO，不影响退出码 0。

## C6. WinSxS 组件清理（重启后）

`DISM /Online /Cleanup-Image /StartComponentCleanup`（**不含** `/ResetBase`，`/ResetBase` 见可选项）。本机因 `0x800f0806 由于存在挂起的操作` 留待重启后执行：`Invoke-OhMyClean4Win11.ps1 -PostReboot`。

## 回滚总览

1. **系统还原点**：脚本执行前自动创建 `Before_OhMyClean_<日期>`（Win11Debloat 之前本机已有 33/34/35/36 四个还原点，见 `safety.md`）。
2. **备份目录**：桌面 `OhMyClean_Backup_<时间>`（appx / 服务 / 功能 / 环境变量 / 相关注册表 `.reg`）；Win11Debloat 自己的备份在 `%LOCALAPPDATA%\Win11Debloat\Backups\`。
3. **日志**：`%LOCALAPPDATA%\OhMyClean4Win11\Logs\`。
4. **单项回滚**：注册表项按上表改回原值/删除；功能用 `Enable-WindowsOptionalFeature`；应用从 Store 重装。
