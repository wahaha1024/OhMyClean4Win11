# 安全、保护项与回滚

## 一、必须保护的项目（脚本不触碰）

### Windows Hello / 指纹登录（重点）

脚本和验收脚本**不会**修改、禁用或删除下列对象：

| 对象 | 本机实测状态（保持正常） |
|---|---|
| 服务 `WbioSrvc` | `Automatic` / Stopped（按需启动） |
| 服务 `NgcSvc` | `Manual` / Running |
| 服务 `NgcCtnrSvc` | `Manual` / Running |
| 服务 `KeyIso` | `Manual` / Running |
| 服务 `VaultSvc` | `Manual` / Running |
| 服务 `SamSs` | `Automatic` / Running |
| `C:\Windows\System32\WinBioDatabase\*.DAT` | 2 个文件完好 |
| 指纹设备 `Goodix fingerprint` | 状态 OK |
| 策略 `HKLM\SOFTWARE\Policies\Microsoft\Biometrics` | 无禁用键 |

`Test-OhMyClean4Win11.ps1` 会检查上述状态；如果某项缺失会报 FAIL 提醒你。

### 保留的系统应用（默认不动）

- **默认保留**：Microsoft Edge、OneDrive（含 `OneDrive.Photos` / `OneDriveSync`）、Microsoft Store、Photos、Windows Terminal、Notepad、Calculator、Paint、ScreenSketch、DesktopAppInstaller、音频驱动应用、输入法/中文语言包。
- **用户自己的软件**：浏览器、即时通讯、开发工具等第三方应用均不触碰（脚本只按固定的系统包名单操作）。
- **不要卸载**：`Microsoft.VCLibs.*`、`Microsoft.UI.Xaml.*`、`Microsoft.WindowsAppRuntime.*`、`Microsoft.SecHealthUI`、`Microsoft.DesktopAppInstaller`（Store 与许多应用依赖它们）。
- **打印相关**：保留 `Printing-Foundation-Features`、`Printing-Foundation-InternetPrinting-Client`、`SmbDirect`、`MediaPlayback`；`Spooler` 服务由用户自行决定（本机已禁用）。
- **位置服务**：默认保持开启——不写入 `DisableLocation` 策略，位置权限（`ConsentStore\location\Value`）不被设为 `Deny`。
- **Windows Defender**：脚本不默认停用（若设备没有第三方杀软，请保留 Defender 并不要应用 ReviOS Playbook）。

### 要慎用的可选项

- `winre`（禁用恢复环境）、`winsxs-reset-base`（不可卸载更新）、`services`（远程桌面/搜索/SysMain）——仅在明确不需要时使用，先建还原点。
- `edge`、`onedrive` 会移除对应程序，影响依赖它们的场景（如 IE 兼容、OneDrive 同步）。

## 二、改动前自动做的保护

执行 `Invoke-OhMyClean4Win11.ps1 -Default`（或任何带 `-Include` 的运行）时：

1. **系统还原点**
   - 调用 `Checkpoint-Computer -Description 'Before_OhMyClean_<日期>' -RestorePointType MODIFY_SETTINGS`。
   - 为绕过 Win11 默认 24 小时内只允许一个还原点的限制，脚本会临时把 `HKLM\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore\SystemRestorePointCreationFrequency` 设为 `0`，完成后恢复原值（原来没有则删除）。本机之前也用过同样办法，已恢复删除。
   - 若系统保护被关闭或组策略禁用还原点，`Checkpoint-Computer` 会失败：脚本记录 WARN 并继续，此时请务必依靠备份目录或先手动开启「系统保护」。
   - 跳过：`-SkipRestorePoint`（不推荐）。
2. **备份目录**：桌面 `OhMyClean_Backup_<yyyyMMdd_HHmmss>\`
   - `appx_allusers_before.csv`、`appx_provisioned_before.csv`
   - `services_before.csv`（含 `StartMode`，回滚服务时照它改回）
   - `features_before.csv`
   - `env_machine_path.txt`、`env_user_path.txt`
   - 相关注册表导出的 `.reg`（`reg export`）：`HKLM\SOFTWARE\Policies\Microsoft\Windows`、`DataCollection`、`ConsentStore\location`、`HKCU\...\Explorer\Advanced`、`ContentDeliveryManager`、`Search`、`AdvertisingInfo`、`BackgroundAccessApplications`、`InputPersonalization`、`Personalization\Settings`、`Siuf`、`AppHost`、`UserProfileEngagement`。
   - 可在 `-BackupDir <目录>` 自定义位置。
3. **日志目录**：`%LOCALAPPDATA%\OhMyClean4Win11\Logs\OhMyClean4Win11-<时间>.log`（每条 OK / WARN / ERROR / WhatIf 都落盘）。
4. **不自动重启**：所有 `Disable-WindowsOptionalFeature` 带 `-NoRestart`，脚本结束会打印待重启提示。
5. **干跑**：任何运行加 `-WhatIf` 只打印计划，不建还原点、不写注册表、不改服务。

## 三、实测参考机（2026-12-18）备份结构示例

- 还原点：`Before_ReviOS_Debloat`、`Before_Win11Debloat`、`Before_TinyDeBloat`、`Before_TinyNoReboot`。
- 基线备份：`%USERPROFILE%\Desktop\OhMyClean_Backup_<时间戳>\`（`services_before.csv`、`appx_allusers_before.csv`、`appx_provisioned_before.csv`、`features_before.csv`、`env_machine_path.txt`、`env_user_path.txt`、`reg_*.reg`）。
- Win11Debloat 注册表备份：`%LOCALAPPDATA%\Win11Debloat\Backups\Win11Debloat-RegistryBackup-<时间戳>.json`。
- Win11Debloat 日志：`%LOCALAPPDATA%\Win11Debloat\Logs\Win11Debloat.log`。

## 四、如何回滚

### 方式 A：系统还原（推荐）

1. `Win + R` → `rstrui.exe` → 下一步 → 选择 `Before_OhMyClean_<日期>`（或 `Before_TinyNoReboot` 等）。
2. 还原只影响系统文件、注册表、程序；个人文件通常不受影响，但桌面/文档中新增文件建议先备份。

### 方式 B：区域回滚（不想整体还原）

- **注册表**：双击备份目录的 `.reg` 导入；或按 `default-checklist.md` 的表格逐项改回/删除。
- **Win11Debloat**：运行 Win11Debloat 的 Restore 功能（或 `Win11Debloat.ps1 -RunSavedSettings` 前先查看其备份）；Win11Debloat 自带 `%LOCALAPPDATA%\Win11Debloat\Backups\` 注册表备份。
- **Windows 功能**：
  ```powershell
  Enable-WindowsOptionalFeature -Online -FeatureName <名称>
  ```
- **服务**：对照 `services_before.csv` 的 `StartMode` 恢复单个或多个服务：
  ```powershell
  # 单个恢复
  Set-Service -Name <名> -StartupType Automatic   # 或 Manual / Disabled

  # 批量对比当前与备份差异（只读预览）
  $before = Import-Csv "$env:USERPROFILE\Desktop\OhMyClean_Backup_<时间>\services_before.csv"
  $now = Get-CimInstance Win32_Service | Group-Object Name -AsHashTable
  $before | Where-Object { $now[$_.Name] -and $now[$_.Name].StartMode -ne $_.StartMode } |
    Select-Object Name, @{n='Before';e={$_.StartMode}}, @{n='Now';e={$now[$_.Name].StartMode}}
  ```
- **应用**：从 Microsoft Store 重新安装（如相机、PC Manager、Store Purchase App 等）。
- **缓存**：Temp 内容本来就无需恢复；DISM 清理不可逆，但无副作用。

### 方式 C：ReviOS 单独回滚

见 `revios-guide.md` 第四节（系统还原到 `Before_ReviOS_Debloat` 或重置此电脑）。

## 五、其他注意事项

- **需要管理员权限**的 PowerShell；脚本会检查，非管理员且非 `-WhatIf` 直接退出。
- 脚本只在 Windows 11（Build ≥ 22000）上运行。
- 首次在别的设备运行前，建议先读 `default-checklist.md` 与 `optional-checklist.md`，确认「保留什么 / 不要什么」。
- 本脚本不涉及任何网络上传；`-WithWin11Debloat` 找不到本地 Win11Debloat 时会尝试从 GitHub 下载官方压缩包（`Raphire/Win11Debloat`），失败则提示手动下载。
