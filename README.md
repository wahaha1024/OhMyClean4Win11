<div align="center">

# 🧹 OhMyClean4Win11

**一套实测过、可回滚的 Windows 11 精简清单与自动化 Skill**

把 ReviOS Playbook、Win11Debloat 与 tiny11 风格精简整理成「默认勾选 + 可选」两部分，让任何一台 Windows 11 都能安全复用。

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Platform: Windows 11](https://img.shields.io/badge/Platform-Windows%2011-0078D6?logo=windows11&logoColor=white)](#)
[![PowerShell 5.1](https://img.shields.io/badge/PowerShell-5.1-5391FE?logo=powershell&logoColor=white)](#)
[![Claude Code Skill](https://img.shields.io/badge/Skill-Claude%20Code-D97757)](#)
[![PRs Welcome](https://img.shields.io/badge/PRs-welcome-brightgreen.svg)](#)

中文 | [English](README.en.md)

</div>

---

## ✨ 这是什么？

**OhMyClean4Win11** 不是又一个「一键优化」黑盒，而是一份**逐项验证过**的 Windows 11 精简方案：

- ✅ **默认项全部已实测**：2026-12-18 在一台 Windows 11 专业版 24H2（26100.10253）上完整跑通并逐条验收。
- 🛡️ **安全优先**：改动前自动创建系统还原点 + 桌面备份目录 + 完整日志；不碰你的个人软件，不碰 Windows Hello / 指纹。
- 🧩 **默认 vs 可选 + 精细反选**：已经验证过的作为默认勾选；高影响默认项（WSL/Hyper-V、相机、Print to PDF、系统更新）支持 `-Exclude` 随时反选；风险更高或因人而异的（移除 Edge/OneDrive、禁用 WinRE、ResetBase、禁用更多服务等）放进 `-Include` 可选项。
- 🖥️ **既是 Claude Code Skill，也是独立 PowerShell 工具**：`SKILL.md` 给 AI 代理做工作流指引；`scripts/*.ps1` 可以直接在 Windows PowerShell 5.1 运行。
- 🧪 **可干跑**：`-WhatIf` 只打印计划，不做任何系统改动。

> 一句话：**把「精简 Windows 11」变成一份可以 review、可以验证、可以回滚的清单。**

---

## 📊 实测效果（2026-12-18，Windows 11 24H2 26100.10253）

| 指标 | 精简前 | 精简后 | 说明 |
|---|---:|---:|---|
| 空闲内存（重启后） | 3.87 GB | **6.74 GB** | ReviOS 应用后重启实测（+2.87 GB） |
| 进程数（重启后） | 274 | **234** | ReviOS 应用后重启实测（-40 进程） |
| C 盘可用空间 | 25.38 GB | **25.94 GB** | 不重启批次清理缓存释放 +0.56 GB（WinSxS 清理待重启后 `-PostReboot` 进一步释放） |
| 系统应用移除 | — | **12 个** | Win11Debloat 移除 6 个系统包 + 脚本默认项移除 6 个预置/用户应用 |
| 可选功能载荷移除 | — | **29 项** | 含旧协议、虚拟化、旧媒体与旧打印组件（保留打印基础与媒体播放） |

**验证方式**：25 项注册表键值逐项核对、`Get-AppxPackage` / `Get-AppxProvisionedPackage` 查询、`Get-WindowsOptionalFeature` 状态、`WbioSrvc`/`NgcSvc`/`WinBioDatabase`/Biometric 设备检查、第三方用户应用逐一确认完好。

---

## 📋 精简清单

### ✅ 默认勾选（`-Default`，已实测）

| 类别 | 内容 | 数量 |
|---|---|---:|
| **A. ReviOS Playbook 26.10** | AME Wizard 应用 `Revi-PB-26.10.apbx`（手动步骤见指南） | 1 套 |
| **B. Win11Debloat 2026.12.09** | 27 项自定义 tweak：遥测、建议、Copilot、Recall、AI、小组件、Chat、启动延迟、快速启动、文件扩展名、3D 对象等 | 27 |
| **C1. 预置/用户应用移除** | PC Manager、Get Help、CrossDevice、Edge GameAssist、StorePurchaseApp、Camera | 6 |
| **C2. Windows 可选功能** | SMB1、Telnet、TFTP、WorkFolders、Hyper-V、WSL、VirtualPlatform、Containers、LegacyComponents、IIS 旧组件、Windows Media Player、LPD/LPR 打印、Print to PDF、XPS、Defender 离线定义 | 29 |
| **C3. 隐私注册表** | 广告 ID、输入个性化、活动历史、反馈频率、后台应用全局关闭 等（定位保持默认开启） | 14 条 |
| **C4. 缓存清理** | 用户 Temp、Windows Temp、Windows Update 下载缓存（跳过占用文件） | 3 处 |
| **C5. 更新服务** | `wuauserv` / `UsoSvc` / `DoSvc` → Disabled（可用 `-KeepWindowsUpdate` 或 `-Exclude windows-update` 跳过；**重启后可能被 Windows 自动恢复**，见 FAQ） | 3 |
| **C6. WinSxS 清理** | 重启后 `-PostReboot` 执行 `DISM /StartComponentCleanup` | 1 |

> [!IMPORTANT]
> **开发者 / 笔记本用户注意**：`-Default` 按实测清单默认会移除 **WSL / Hyper-V / 容器**（13 项功能）、**Windows 相机**、**Print to PDF / XPS** 并**禁用 Windows 更新服务**。如果这台设备需要保留它们，直接加上 `-Exclude` 即可：
> ```powershell
> .\scripts\Invoke-OhMyClean4Win11.ps1 -Default -WithWin11Debloat -Exclude wsl-hyperv,camera,print-pdf,windows-update
> ```

> 明细、实测证据与回滚方法：[`references/default-checklist.md`](references/default-checklist.md) · ReviOS 手动步骤：[`references/revios-guide.md`](references/revios-guide.md)

### ☑️ 可选项（`-Include <id>`，默认不执行）

| ID | 项 | 收益 | 风险提示 |
|---|---|---|---|
| `edge` | 移除 Microsoft Edge | 省空间、少后台 | 依赖 Edge 的场景受影响 |
| `onedrive` | 卸载 OneDrive | 去同步/自启 | 先确认云端已备份 |
| `winre` | 禁用 Windows RE | 释放 ~500 MB | 失去重置/恢复环境 |
| `old-drivers` | 列出旧驱动（只读） | 便于人工清理 | 脚本不自动删除 |
| `winsxs-reset-base` | DISM `StartComponentCleanup /ResetBase` | 进一步缩小 WinSxS | 已装更新无法卸载 |
| `services` | 禁用 SysMain、WSearch、远程桌面相关、PushToInstall 等 9 个服务 | 减内存/后台 | 远程桌面/搜索等不可用 |
| `smartscreen` | 关闭 SmartScreen | 减少联网检查 | 防护下降 |
| `notification-suggestions` | 关闭系统建议/通知内容 | 少打扰 | — |
| `uwp-extra` | 移除天气、新闻、地图、Xbox 等系统 UWP | 省空间 | 对应应用不可用 |
| `disable-updates` | 显式禁用 Windows 更新 | 不自动更新 | 安全更新停止 |

> 完整说明与手动命令：[`references/optional-checklist.md`](references/optional-checklist.md)

---

## 🚀 快速开始

### 方式 A：作为 Claude Code / Orca Skill 使用（推荐）

```bash
git clone https://github.com/wahaha1024/OhMyClean4Win11.git ~/.claude/skills/OhMyClean4Win11
```

然后在 Claude Code / Orca 里直接说：「用 OhMyClean4Win11 精简这台 Windows 11」或「检查我的 Windows 11 精简到哪一步了」。AI 会按 `SKILL.md` 的工作流：巡检 → 询问默认/可选项 → 备份 → 执行 → 验收 → 提示重启。

### 方式 B：直接跑 PowerShell 脚本

```powershell
# 1) 先干跑：只打印计划，不改任何东西
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Invoke-OhMyClean4Win11.ps1 -Default -WithWin11Debloat -WhatIf

# 2) 正式执行默认项 + Win11Debloat 27 项 tweak
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Invoke-OhMyClean4Win11.ps1 -Default -WithWin11Debloat

# 2b) 开发者常用：保留 WSL/Hyper-V 与系统更新
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Invoke-OhMyClean4Win11.ps1 -Default -WithWin11Debloat -Exclude wsl-hyperv,windows-update

# 3) 验收（只读；仅跑 -Default 未跑 Win11Debloat 时加 -WithoutWin11Debloat；AI/脚本可加 -Json）
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Test-OhMyClean4Win11.ps1

# 4) 重启后收尾（DISM 组件清理）
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Invoke-OhMyClean4Win11.ps1 -PostReboot
```

需要**管理员 PowerShell**。Win11Debloat 位置可用 `-Win11DebloatPath <Win11Debloat.ps1 路径>` 指定；不指定时脚本会自动探测桌面/下载目录，找不到会尝试从 GitHub 下载 2026.12.09 版本。

### 方式 C：只读指南（手动操作）

- ReviOS Playbook 由 AME Wizard 图形界面应用，只能手动：见 [`references/revios-guide.md`](references/revios-guide.md)。
- 不想要自动化？[`references/default-checklist.md`](references/default-checklist.md) 里每一项都给了命令与验证方法，可逐条复制执行。

---

## 🧭 执行流程

```mermaid
flowchart TD
    A[阶段 0 巡检] --> B{选择范围}
    B -->|默认| C[建还原点 + 桌面备份]
    B -->|可选项| C
    C --> D[执行默认项 / Win11Debloat]
    C --> E[执行可选项 -Include]
    D --> F[验收 Test-OhMyClean4Win11.ps1]
    E --> F
    F --> G{有挂起重启?}
    G -->|是| H[重启 Windows]
    H --> I[-PostReboot: DISM StartComponentCleanup]
    I --> J[再次验收 / 回滚看日志]
    G -->|否| J
```

1. **巡检**：系统版本、管理员权限、是否已有挂起重启、Hello/指纹服务是否正常。
2. **备份**：`Checkpoint-Computer` 建还原点 `Before_OhMyClean_<日期>`；桌面生成 `OhMyClean_Backup_<时间>`（appx、服务、功能、环境变量、相关 `.reg`）。
3. **执行**：默认项 + 可选项；每条动作写入 `%LOCALAPPDATA%\OhMyClean4Win11\Logs\`。
4. **验收**：注册表、应用、功能、Hello/指纹、重启状态一次性检查。
5. **收尾**：重启后 `-PostReboot` 跑 DISM 组件清理。

---

## ⚙️ 脚本参数

| 参数 | 说明 |
|---|---|
| `-Default` | 应用默认项 |
| `-Exclude <ids>` | 从默认项中反选保留的模块，逗号分隔：`wsl-hyperv`、`camera`、`print-pdf`、`windows-update`、`cache` |
| `-Include <ids>` | 可选项，逗号分隔，如 `-Include edge,winre` |
| `-WithWin11Debloat` | 调用 Win11Debloat + `scripts/win11debloat-config.json` |
| `-Win11DebloatPath <路径>` | 手动指定 `Win11Debloat.ps1` 或其目录 |
| `-PostReboot` | 重启后收尾：`DISM /Online /Cleanup-Image /StartComponentCleanup` |
| `-KeepWindowsUpdate` | 跳过禁用 Windows 更新服务 |
| `-BackupDir <目录>` | 自定义备份目录 |
| `-SkipRestorePoint` | 跳过创建还原点（不推荐） |
| `-LogPath <文件>` | 自定义日志路径 |
| `-WhatIf` | 干跑，只打印计划 |

---

## 🛡️ 安全与回滚

**脚本默认不会改动的东西（保护项）：**

- 🖐️ **Windows Hello / 指纹**：`WbioSrvc`、`NgcSvc`、`NgcCtnrSvc`、`KeyIso`、`VaultSvc`、`SamSs`、`WinBioDatabase\*.DAT`、Goodix 等 Biometric 设备——验收脚本会逐一确认正常。
- 🧑💻 **用户应用**：浏览器、即时通讯、开发工具等第三方软件完全不触碰（脚本只按固定系统包名单操作）。
- 🧰 **系统应用保留**：Edge、OneDrive、Microsoft Store、Photos、Windows Terminal、Notepad、Calculator、Paint、ScreenSketch、DesktopAppInstaller、中文输入法/语言包、蓝牙服务。
- 🖨️ **功能保留**：`MediaPlayback`、`Printing-Foundation-Features`、`Printing-Foundation-InternetPrinting-Client`、`SmbDirect`。
- 📍 **定位（位置服务）**：默认保持开启——不写 `DisableLocation` 策略，也不把定位权限设为 `Deny`（验收脚本会确认定位未被禁用）。
- 🛑 **不自动重启**；**不默认关 Defender**。

**出问题怎么办：**

| 场景 | 操作 |
|---|---|
| 想整体回退 | `Win + R` → `rstrui.exe` → 选择 `Before_OhMyClean_<日期>` |
| 单项注册表 | 双击备份目录中的 `.reg`，或按默认清单表格改回/删除 |
| 服务/功能 | 对照 `services_before.csv` / `features_before.csv`；功能用 `Enable-WindowsOptionalFeature -Online -FeatureName <名>` |
| 应用 | 从 Microsoft Store 重新安装 |
| Win11Debloat | `%LOCALAPPDATA%\Win11Debloat\Backups\Win11Debloat-RegistryBackup-*.json` |

完整说明：[`references/safety.md`](references/safety.md)

---

## 📁 仓库结构

```
OhMyClean4Win11/
├── README.md                          # 本文档
├── README.en.md                       # English summary
├── LICENSE                            # MIT
├── SKILL.md                           # Claude Code Skill 入口
├── scripts/
│   ├── Invoke-OhMyClean4Win11.ps1     # 主执行脚本（-Default / -Include / -PostReboot / -WithWin11Debloat）
│   ├── Test-OhMyClean4Win11.ps1       # 只读验收脚本
│   └── win11debloat-config.json       # Win11Debloat 27 项自定义配置
└── references/
    ├── default-checklist.md           # 默认项逐项清单（含实测证据）
    ├── optional-checklist.md          # 可选项逐项清单
    ├── revios-guide.md                # AME Wizard + ReviOS Playbook 手动指南
    └── safety.md                      # 保护项 / 备份 / 回滚
```

---

## ❓ FAQ

**Q：为什么 ReviOS 不自动执行？**
A：ReviOS Playbook 依赖 AME Wizard 图形界面与系统完整性校验，无法静默应用；且它会关闭 Defender。因此作为「默认勾选但需人工操作」的前置步骤，步骤和验收写在 `references/revios-guide.md`。

**Q：Win11Debloat 是必须的吗？**
A：不是。`-Default` 单独就会应用内置的脚本默认项；`-WithWin11Debloat` 才联动 Win11Debloat 的 27 项 tweak。两者重叠部分以先执行者为准，重复运行是幂等的。

**Q：为什么不禁用 Defender / SysMain / WSearch？**
A：Defender 禁用需要第三方杀软兜底；SysMain/WSearch 对多数人仍有用。它们放在可选项里，由你决定。

**Q：运行后提示 CBS RebootPending 怎么办？**
A：正常。功能载荷移除需要重启完成：重启 Windows 后执行 `Invoke-OhMyClean4Win11.ps1 -PostReboot` 即可。

**Q：重启后 Windows 更新服务（wuauserv / UsoSvc / DoSvc）又变回 Manual / Automatic 了？**
A：实测（Windows 11 24H2 26100.6899）完成 `CBS RebootPending` 重启后，Windows 会自行恢复这 3 个服务的启动类型（`wuauserv` → Manual、`UsoSvc` → Automatic、`DoSvc` → Manual），疑似 Windows Update Medic Service（`WaaSMedicSvc`）的自我修复。需要保持禁用时，重启后重新禁用：`wuauserv` / `UsoSvc` 用 `Set-Service -StartupType Disabled`；`DoSvc` 的 `Set-Service` 会被拒绝访问，改写注册表 `HKLM\SYSTEM\CurrentControlSet\Services\DoSvc\Start = 4`（DWord）。下次重启仍可能再次被恢复；验收脚本对这 3 个服务只输出 INFO，不影响退出码。详见 [`references/default-checklist.md`](references/default-checklist.md) C5。

**Q：和 WinUtil / Sophia Script / Optimizer 能一起用吗？**
A：不建议直接叠加全量运行——与本清单高度重叠且可能误伤。只挑本清单没有的单项，一次一种，并先建还原点。

**Q：卸载了相机 / Store Purchase App 会不会影响 Store？**
A：Store 本体保留（`Microsoft.WindowsStore`），`Microsoft.StorePurchaseApp` 只影响旧版购买弹窗流程，实测 Store 与已装应用正常。

---

## 🙏 致谢

- [ReviOS Playbook](https://github.com/meetrevision/playbook) 与 [AME Wizard](https://ameliorated.io/) — 系统级精简 playbook
- [Raphire/Win11Debloat](https://github.com/Raphire/Win11Debloat) — 精细的 Windows 11 tweak 工具（MIT）
- [tiny11builder](https://github.com/ntdevlabs/tiny11builder) — tiny11 风格精简的灵感来源
- 以及所有愿意在改动前先建还原点的人 😄

---

## 📄 License

[MIT](LICENSE) © 2026 wahaha1024

> ⚠️ 精简系统有风险：请务必先了解每一项的作用，保留还原点与备份，并在自己的设备上实际验收后再用于生产环境。本项目按「现状」提供，不对任何数据丢失或系统故障负责。
