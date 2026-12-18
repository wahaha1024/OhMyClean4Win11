# 可选精简项（未默认执行）

> 这些是 2026-12-18 评估后**未在本机执行**的项，作为 `scripts/Invoke-OhMyClean4Win11.ps1 -Include <id>` 的可选项。
> 每一项都写明了收益、风险与手动命令。执行前请确认自己用不到对应功能。

## 快速索引

| ID | 项 | 收益 | 主要风险 | 需重启 | 本机状态 |
|---|---|---|---|---|---|
| `edge` | 移除 Microsoft Edge | 省空间、少后台 | 部分系统 WebView 场景/IE 兼容模式依赖 Edge | 否 | 未执行（保留） |
| `onedrive` | 卸载 OneDrive | 省空间、去自启 | 同步停止，需先备份云端文件 | 否 | 未执行（保留） |
| `winre` | 禁用 Windows RE | 释放恢复分区 ~500 MB | 失去重置此电脑/恢复环境/部分修复 | 否 | 未执行（WinRE Enabled） |
| `old-drivers` | 清理旧驱动 | 释放驱动仓空间 | 误删正在使用/回滚需要的驱动 | 否 | 未执行（只读列出） |
| `winsxs-reset-base` | WinSxS ResetBase | 进一步缩小 WinSxS | 已安装更新无法卸载 | 否（需无挂起重启） | 未执行 |
| `services` | 禁用更多服务 | 减少内存/后台 | 远程桌面、搜索、蓝牙等不可用 | 否 | 未执行（SysMain/WSearch 仍在运行） |
| `smartscreen` | 关闭 SmartScreen | 减少联网检查 | 下载/运行未知程序的防护下降 | 否 | 未执行 |
| `notification-suggestions` | 关闭通知/建议 | 减少打扰 | 可能影响部分系统提示 | 否 | 未执行 |
| `uwp-extra` | 移除更多系统 UWP | 省空间 | 天气/新闻/地图/游戏应用被移除 | 否 | 未执行 |
| `disable-updates` | 显式禁用 Windows 更新 | 不自动更新 | 安全更新停止 | 否 | 默认项已包含（`-KeepWindowsUpdate` 可跳过） |

---

## 1. `edge` — 移除 Microsoft Edge

- 实现：调用 Win11Debloat 的 `-ForceRemoveEdge`（脚本会自动定位 Win11Debloat；也可以手动运行）。
  ```powershell
  powershell -NoProfile -ExecutionPolicy Bypass -File .\Win11Debloat.ps1 -ForceRemoveEdge -Silent
  ```
- 影响：Edge 及其桌面/任务栏快捷方式被卸载；系统自带的 WebView2 运行时保留（不要一起删）。
- 回滚：从 Microsoft 官网重新安装 Edge，或从系统还原点恢复。

## 2. `onedrive` — 卸载 OneDrive

- 实现：停止 OneDrive 进程 → 运行 `%SystemRoot%\SysWOW64\OneDriveSetup.exe /uninstall`（不存在则 `System32\OneDriveSetup.exe`）→ 删除 `%LOCALAPPDATA%\Microsoft\OneDrive` 与 `%ProgramFiles%\Microsoft OneDrive` 残留。
- 影响：OneDrive 文件同步停止；本地文件不受影响，但请先确认云端内容已同步/备份。
- 回滚：重新下载安装 OneDrive 并登录。

## 3. `winre` — 禁用 Windows 恢复环境

- 实现：`reagentc /disable`，把 `winre.wim` 从恢复分区移回 `C:\Windows\System32\Recovery`，可再 `attrib +h +s` 或删除释放空间。
- 当前本机：`reagentc /info` 显示 WinRE Enabled（未动）。
- 影响：重置此电脑、高级启动修复、WinRE 启动项不可用；**不建议在主力机上做**。
- 回滚：`reagentc /enable`。

## 4. `old-drivers` — 清理旧驱动

- 实现：脚本**只读**列出驱动并保存到备份目录 `pnputil_drivers.txt`，不自动删除。
  ```powershell
  pnputil /enum-drivers
  # 人工确认某个 oemXX.inf 未被使用且不需要回滚后：
  pnputil /delete-driver oemXX.inf /uninstall /force
  ```
- 风险：误删当前正在使用的驱动会导致设备失效；建议只在换过大量硬件的旧机上做。

## 5. `winsxs-reset-base` — WinSxS ResetBase

- 实现：`DISM /Online /Cleanup-Image /StartComponentCleanup /ResetBase`（`-PostReboot -Include winsxs-reset-base`）。
- 影响：清理被取代的组件版本，**之后无法卸载已安装的 Windows 更新**（可用系统还原点回滚）。
- 注意：存在挂起重启（`CBS RebootPending`）时 DISM 会报 `0x800f0806`，必须先重启。

## 6. `services` — 禁用更多服务

脚本禁用下列服务（`Set-Service -StartupType Disabled`）：

| 服务 | 作用 | 影响 |
|---|---|---|
| `SysMain` | 预读取/Fetch | 开机后首次启动大程序稍慢 |
| `WSearch` | Windows 搜索索引 | 开始菜单/文件搜索变慢（Windows 11 搜索仍可用但索引没有） |
| `TermService` | 远程桌面服务 | 无法被远程桌面连接 |
| `SessionEnv` | 远程桌面配置 | 同上 |
| `UmRdpService` | 远程桌面重定向 | 同上 |
| `PushToInstall` | 推送安装（Store 远程安装） | 手机端推送安装到电脑不可用 |
| `RemoteRegistry` | 远程注册表 | 域管理/远程管理工具可能受限 |
| `MapsBroker` | 离线地图 | 地图应用不可用 |
| `RetailDemo` | 零售演示模式 | 无（仅专卖店演示机用） |

- **不要禁用**：`WbioSrvc`、`NgcSvc`、`NgcCtnrSvc`、`KeyIso`、`VaultSvc`、`SamSs`（Windows Hello/指纹）、`bthserv`（蓝牙）、`Spooler` 如仍需打印。
- 回滚：`Set-Service -Name <名> -StartupType Automatic|Manual`（原始启动类型见备份目录 `services_before.csv`）。

## 7. `smartscreen` — 关闭 SmartScreen

- 实现：
  - `HKLM\SOFTWARE\Policies\Microsoft\Windows\System\EnableSmartScreen = 0` (DWord)
  - `HKCU\Software\Microsoft\Windows\CurrentVersion\AppHost\EnableWebContentEvaluation = 0` (DWord)
- 风险：下载未知程序/访问钓鱼站时少一层拦截，请确保有替代防护。

## 8. `notification-suggestions` — 关闭通知/建议

- 实现：
  - `HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager`：`SubscribedContent-338389Enabled = 0`、`SubscribedContent-338388Enabled = 0`、`SubscribedContent-353694Enabled = 0`、`SubscribedContent-353696Enabled = 0`、`SilentInstalledAppsEnabled = 0`、`SystemPaneSuggestionsEnabled = 0`、`SoftLandingEnabled = 0`
  - `HKCU\Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement\ScoobeSystemSettingEnabled = 0`
- 说明：默认批次没有动通知，避免全局通知被关掉；该选项只关建议类内容。

## 9. `uwp-extra` — 移除更多系统 UWP 应用

脚本移除（存在才删，不存在跳过）：
`Microsoft.BingWeather`、`Microsoft.BingNews`、`Microsoft.MicrosoftSolitaireCollection`、`Microsoft.People`、`Microsoft.WindowsMaps`、`Microsoft.ZuneMusic`、`Microsoft.ZuneVideo`、`Microsoft.GamingApp`、`Microsoft.XboxApp`、`Microsoft.XboxGamingOverlay`、`Microsoft.XboxGameOverlay`、`Microsoft.XboxIdentityProvider`、`Microsoft.XboxSpeechToTextOverlay`、`Microsoft.Xbox.TCUI`

- 如仍在用 Office，**不要**移除 `Microsoft.Office.ActionsServer` / `Microsoft.OfficePushNotificationUtility`；如用「照片」或「截图工具」，保留 `Microsoft.Windows.Photos` / `Microsoft.ScreenSketch`（脚本默认不动）。
- 回滚：从 Microsoft Store 重新安装对应应用。

## 10. `disable-updates` — 禁用 Windows 更新

- 默认项已包含（`wuauserv` / `UsoSvc` / `DoSvc` → Disabled）；如果运行时加了 `-KeepWindowsUpdate`（或 `-Exclude windows-update`）事后又想关，可单独执行 `-Include disable-updates`。
- 回滚：`Set-Service -Name wuauserv -StartupType Manual`（`UsoSvc`/`DoSvc` 原始一般为 Manual/Automatic，见 `services_before.csv`），再打开「设置 → Windows 更新」检查更新。

---

## 不建议直接叠加运行的第三方「一键优化」

| 工具 | 结论 |
|---|---|
| WinUtil (Chris Titus Tech) | 与本文档默认项大量重叠（遥测、Copilot、Widgets、服务等），全量勾选可能误关 Defender/Store 等 |
| Sophia Script | 细粒度很强但默认会动很多服务与策略，与 ReviOS/Win11Debloat 叠加易重复/冲突 |
| Optimizer | 行为激进（含遥测拦截、服务禁用），与已做项重叠且可能触发安全软件拦截 |

如果确实要用，建议**只挑默认清单里没有的单项**，一次运行一种，并先建好还原点。

## 已知未做的小项

- `HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\DeliveryOptimization` / DeliveryOptimization 缓存：本机无缓存。
- `Windows.old`：本机不存在（无需清理）。
- `C:\hiberfil.sys`：本机不存在（休眠已关闭）。
- `Search\BackgroundAppGlobalToggle`：ACL 拒绝（已列为默认项的尽力项）。
- `C:\Windows\SoftwareDistribution\Download` 内被占用的 38.1 MB 残留。
