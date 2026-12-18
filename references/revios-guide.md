# ReviOS Playbook 手动指南（AME Wizard）

> ReviOS Playbook 通过 AME Wizard 图形界面应用，**无法由脚本静默执行**，所以在本技能里作为「默认勾选但需手动操作」的一步，放在 Win11Debloat / 脚本批次之前执行。

## 适用范围

- Windows 11 24H2（本机实测：专业版 26100.10253）；Windows 10 也可用，但本文验证数据仅来自 Win11。
- **仅限原版/未激活修改的系统**：AME Wizard 会校验系统文件完整性，第三方「精简版」系统通常无法应用。
- **先创建系统还原点 + 备份重要数据**（见 `safety.md`）。

## 一、准备

1. 下载 **AME Wizard**：
   - 官方地址：`https://download.ameliorated.io/AME%20Beta.zip`
   - 解压后运行 `AME Beta.exe`（需要管理员权限，会自动以当前用户提权）。
2. 下载 **ReviOS Playbook**：
   - 官方发布页：`https://github.com/meetrevision/playbook/releases`
   - 本机使用的版本：`Revi-PB-26.10.apbx`（从 `D:\下载下载下载\Revi-PB-26.10.apbx` 获取）。
3. 临时关闭第三方杀软对 `AME Beta.exe` 的拦截（本机有火绒时，若向导卡住可临时退出火绒，完成后再打开）。

## 二、应用步骤

1. 运行 `AME Beta.exe` → `Start` → 把 `Revi-PB-26.10.apbx` 拖入（或 `Select playbook`）。
2. 按向导逐页确认，进入 **Feature selection**（可选功能页）：
   - 默认勾选即可；本机实测保持默认：**不移除 Edge、不移除 OneDrive、不删除 UWP 应用**。
   - 如出现浏览器相关选项，**不要点 `Keep mine`**：该按钮在 26.10 版本会触发 `NullReferenceException` / `InvalidOperationException` 导致向导崩溃；直接选向导推荐的继续项或跳过该项。
3. 点击 `Apply` → 等待跑完 → 按提示重启（也可稍后与后续步骤一起重启）。
4. 重启后开始菜单会出现 **Revision Tool**（用于开关 ReviOS 的部分选项，例如休眠、更新策略等；不需要动它）。

## 三、验收命令（管理员 PowerShell）

```powershell
# Revision 标记
Test-Path 'HKLM:\SOFTWARE\Revision\Revision Tool'
Get-ChildItem 'C:\ProgramData\Microsoft\Windows\Start Menu\Programs' -Recurse -Filter 'Revision Tool.lnk' | Select-Object FullName

# 禁用服务数量对比（需要之前导出的 services_before.csv）
$before = (Import-Csv 'C:\Users\<你>\Desktop\ReviOS_Backup_20261218\services_before.csv' | Where-Object StartMode -eq 'Disabled').Count
$now = (Get-CimInstance Win32_Service | Where-Object StartMode -eq 'Disabled').Count
"Disabled services: $before -> $now"

# 确认 Edge / OneDrive 仍在
Test-Path 'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe'
Test-Path 'C:\Program Files\Microsoft OneDrive\OneDrive.exe'

# 系统版本未变
Get-CimInstance Win32_OperatingSystem | Select-Object Caption, Version, BuildNumber
```

本机 2026-12-18 实测结果：

| 指标 | 应用前 | 应用后 |
|---|---:|---:|
| Disabled 服务数 | 46 | 47（仅新增 `GraphicsPerfSvc`） |
| UWP 应用数 | 153 | 153 |
| Edge / OneDrive | 在 | 在 |
| 系统版本 | 26100.10253 | 26100.10253 |
| 空闲内存（重启后） | 3.87 GB | 6.74 GB |
| 进程数（重启后） | 274 | 234 |

## 四、回滚

- 最简单：系统还原 → 选择应用 ReviOS 之前自动/手动创建的还原点（本机为 `Before_ReviOS_Debloat`）。
- Revision Tool 可在重启后反选部分选项。
- 严重问题且无还原点：在「设置 → 系统 → 恢复」里用重置此电脑（保留文件）。

## 五、已知注意

- Playbook 会关闭 Windows Defender 的实时保护。**没有第三方杀软的设备不建议应用**，或应用前确认有替代防护。
- Playbook 会调整 Windows 更新策略与服务（本机当时 `wuauserv` 被停用过，后来为跑 Win11Debloat 临时恢复过，最终再由 OhMyClean4Win11 的 `-Default` 统一禁用 `wuauserv` / `UsoSvc` / `DoSvc`）。
- AME Wizard 运行期间不要关闭窗口或重启电脑；若崩溃可重启后重新运行（它支持从上次状态重试）。
