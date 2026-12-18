#Requires -Version 5.1
<#
.SYNOPSIS
OhMyClean4Win11 — 安全、可回滚的 Windows 11 精简脚本（默认项 + 可选项）。

.DESCRIPTION
默认项（-Default）：2026-12-18 在 Windows 11 专业版 24H2 (26100.10253) 上实测过的精简，
不含任何用户个人应用，不触碰 Windows Hello / 指纹组件。

  - 移除 6 个预置/用户系统应用（PC Manager、Get Help、CrossDevice、Edge.GameAssist、StorePurchaseApp、Camera）
  - 关闭/移除 29 个 Windows 可选功能载荷（SMB1、Telnet、TFTP、WorkFolders、Hyper-V、WSL、容器、旧版 WMP、LPD/LPR 打印等）
  - 写入 16 条隐私相关注册表（广告 ID、输入个性化、活动历史、位置、反馈、后台应用）
  - 清理 Temp 与 SoftwareDistribution\Download 缓存（跳过占用中的文件）
  - 禁用 Windows 更新服务 wuauserv / UsoSvc / DoSvc（用 -KeepWindowsUpdate 或 -Exclude windows-update 可跳过）
  - 可选调用 Win11Debloat（-WithWin11Debloat）执行 scripts/win11debloat-config.json 中的 27 项 tweak

默认项反选（-Exclude <id>[,<id>...]）：
  wsl-hyperv, camera, print-pdf, windows-update, cache

可选项（-Include <id>[,<id>...]）：
  edge, onedrive, winre, old-drivers, winsxs-reset-base, services,
  smartscreen, notification-suggestions, uwp-extra, disable-updates

安全机制：先创建系统还原点 + 桌面备份目录；日志写入 %LOCALAPPDATA%\OhMyClean4Win11\Logs；
所有改动支持 -WhatIf 干跑；脚本不自动重启。

.PARAMETER Default
应用默认项。

.PARAMETER Include
应用可选项，多个用逗号分隔：-Include edge,winre

.PARAMETER Exclude
从默认项中反选保留的模块，多个用逗号分隔：-Exclude wsl-hyperv,camera,print-pdf,windows-update,cache

.PARAMETER PostReboot
重启后收尾：执行 DISM /Online /Cleanup-Image /StartComponentCleanup。
再加 -Include winsxs-reset-base 则追加 /ResetBase。

.PARAMETER WithWin11Debloat
定位 Win11Debloat.ps1 并用 scripts\win11debloat-config.json 以 -Silent 方式执行 27 项 tweak。

.PARAMETER Win11DebloatPath
Win11Debloat.ps1 或所在目录的路径。不传时自动探测桌面/下载/当前目录；
找不到时（非 -WhatIf）会尝试从 GitHub 下载 2026.12.09 官方压缩包到 %TEMP%\OhMyClean4Win11-deps。

.PARAMETER KeepWindowsUpdate
默认项中跳过禁用 Windows 更新服务。

.PARAMETER BackupDir
备份目录，默认 桌面\OhMyClean_Backup_<yyyyMMdd_HHmmss>。

.PARAMETER SkipRestorePoint
跳过创建系统还原点（不推荐）。

.PARAMETER LogPath
日志路径，默认 %LOCALAPPDATA%\OhMyClean4Win11\Logs\OhMyClean4Win11-<yyyyMMdd_HHmmss>.log。

.EXAMPLE
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Invoke-OhMyClean4Win11.ps1 -Default -WhatIf

.EXAMPLE
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Invoke-OhMyClean4Win11.ps1 -Default -WithWin11Debloat

.EXAMPLE
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Invoke-OhMyClean4Win11.ps1 -PostReboot
#>
[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
param(
    [switch]$Default,
    [string[]]$Include = @(),
    [string[]]$Exclude = @(),
    [switch]$PostReboot,
    [switch]$WithWin11Debloat,
    [string]$Win11DebloatPath,
    [switch]$KeepWindowsUpdate,
    [string]$BackupDir,
    [switch]$SkipRestorePoint,
    [string]$LogPath
)

$ErrorActionPreference = 'Continue'
$ProgressPreference = 'SilentlyContinue'

# Normalize -Include / -Exclude (supports both -Include edge,winre and -Include 'edge,winre')
$Include = @($Include | ForEach-Object { ($_ -split ',') } | ForEach-Object { $_.Trim().ToLowerInvariant() } | Where-Object { $_ } | Select-Object -Unique)
$Exclude = @($Exclude | ForEach-Object { ($_ -split ',') } | ForEach-Object { $_.Trim().ToLowerInvariant() } | Where-Object { $_ } | Select-Object -Unique)
$ValidInclude = @('edge', 'onedrive', 'winre', 'old-drivers', 'winsxs-reset-base', 'services', 'smartscreen', 'notification-suggestions', 'uwp-extra', 'disable-updates')
$ValidExclude = @('wsl-hyperv', 'camera', 'print-pdf', 'windows-update', 'cache')

$script:DryRun = [bool]$WhatIfPreference
$script:LogFile = $null
$script:BackupDirUsed = $null
$script:Stats = @{ OK = 0; WARN = 0; ERROR = 0; SKIP = 0; INFO = 0 }

function Write-Log {
    param(
        [Parameter(Mandatory = $true)][string]$Message,
        [ValidateSet('INFO', 'OK', 'WARN', 'ERROR', 'SKIP')][string]$Level = 'INFO'
    )
    $line = '[{0}] [{1}] {2}' -f (Get-Date -Format 'yyyy-MM-dd HH:mm:ss'), $Level, $Message
    if ($Level -eq 'WARN') { Write-Host $line -ForegroundColor Yellow }
    elseif ($Level -eq 'ERROR') { Write-Host $line -ForegroundColor Red }
    elseif ($Level -eq 'OK') { Write-Host $line -ForegroundColor Green }
    elseif ($Level -eq 'SKIP') { Write-Host $line -ForegroundColor DarkGray }
    else { Write-Host $line }
    if ($script:Stats.ContainsKey($Level)) { $script:Stats[$Level] = $script:Stats[$Level] + 1 }
    if ($script:LogFile) {
        try { Add-Content -LiteralPath $script:LogFile -Value $line -Encoding UTF8 -ErrorAction SilentlyContinue } catch { }
    }
}

function Initialize-Log {
    if ($WhatIfPreference) { return }
    if (-not $LogPath) {
        $dir = Join-Path $env:LOCALAPPDATA 'OhMyClean4Win11\Logs'
        if (-not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
        $LogPath = Join-Path $dir ('OhMyClean4Win11-' + (Get-Date -Format 'yyyyMMdd_HHmmss') + '.log')
    } else {
        $dir = Split-Path -Parent $LogPath
        if ($dir -and -not (Test-Path -LiteralPath $dir)) { New-Item -ItemType Directory -Force -Path $dir | Out-Null }
    }
    $script:LogFile = $LogPath
}

function Test-IsAdmin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $p = New-Object Security.Principal.WindowsPrincipal($id)
    return $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Set-RegValue {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$Name,
        [Parameter(Mandatory = $true)]$Value,
        [string]$Type = 'DWord',
        [switch]$BestEffort
    )
    $desc = "$Path\$Name = $Value ($Type)"
    if ($WhatIfPreference) {
        Write-Log "[WhatIf] 设置注册表：$desc"
        return
    }
    try {
        if (-not (Test-Path -LiteralPath $Path)) { New-Item -Path $Path -Force | Out-Null }
        New-ItemProperty -LiteralPath $Path -Name $Name -Value $Value -PropertyType $Type -Force -ErrorAction Stop | Out-Null
        Write-Log "注册表：$desc" 'OK'
    } catch {
        if ($BestEffort) {
            Write-Log "跳过注册表（权限/策略限制）：$desc — $($_.Exception.Message)" 'SKIP'
        } else {
            Write-Log "设置注册表失败：$desc — $($_.Exception.Message)" 'ERROR'
        }
    }
}

function Remove-ProvisionedAndUserApp {
    param([Parameter(Mandatory = $true)][string]$Name)
    if ($WhatIfPreference) {
        Write-Log "[WhatIf] 移除预置 + 用户应用：$Name"
        return
    }
    $touched = $false
    try {
        $prov = @(Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -eq $Name })
        foreach ($p in $prov) {
            Remove-AppxProvisionedPackage -Online -PackageName $p.PackageName -ErrorAction Stop | Out-Null
            Write-Log "已移除预置包：$Name" 'OK'
            $touched = $true
        }
    } catch {
        Write-Log "移除预置包 $Name 失败：$($_.Exception.Message)" 'WARN'
    }
    try {
        $pkgs = @(Get-AppxPackage -AllUsers -Name $Name -ErrorAction SilentlyContinue)
        foreach ($pkg in $pkgs) {
            try {
                Remove-AppxPackage -Package $pkg.PackageFullName -AllUsers -ErrorAction Stop
                Write-Log "已移除所有用户应用：$Name ($($pkg.PackageFullName))" 'OK'
                $touched = $true
            } catch {
                try {
                    Remove-AppxPackage -Package $pkg.PackageFullName -ErrorAction Stop
                    Write-Log "已移除当前用户应用：$Name ($($pkg.PackageFullName))" 'OK'
                    $touched = $true
                } catch {
                    Write-Log "移除应用 $Name 失败：$($_.Exception.Message)" 'WARN'
                }
            }
        }
    } catch {
        Write-Log "枚举应用 $Name 失败：$($_.Exception.Message)" 'WARN'
    }
    if (-not $touched) { Write-Log "未找到 $Name（可能已经移除），跳过。" 'SKIP' }
}

function Disable-FeatureSafe {
    param([Parameter(Mandatory = $true)][string]$Name)
    if ($WhatIfPreference) {
        Write-Log "[WhatIf] 关闭 Windows 功能并移除载荷：$Name"
        return
    }
    try {
        $f = Get-WindowsOptionalFeature -Online -FeatureName $Name -ErrorAction Stop
    } catch {
        Write-Log "功能 $Name 不存在或无法查询，跳过。" 'SKIP'
        return
    }
    if ($f.State -eq 'DisabledWithPayloadRemoved') {
        Write-Log "已是 DisabledWithPayloadRemoved：$Name" 'OK'
        return
    }
    try {
        $res = Disable-WindowsOptionalFeature -Online -FeatureName $Name -Remove -NoRestart -ErrorAction Stop
        $rn = $false
        if ($res -and ($res.PSObject.Properties.Name -contains 'RestartNeeded')) { $rn = [bool]$res.RestartNeeded }
        Write-Log ("已关闭并标记移除载荷：{0}（RestartNeeded={1}）" -f $Name, $rn) 'OK'
    } catch {
        Write-Log "关闭功能 $Name 失败：$($_.Exception.Message)" 'WARN'
    }
}

function Clear-CacheDir {
    param(
        [Parameter(Mandatory = $true)][string]$Path,
        [Parameter(Mandatory = $true)][string]$Label
    )
    if ($WhatIfPreference) {
        Write-Log "[WhatIf] 清理缓存：$Label（$Path）"
        return
    }
    if (-not (Test-Path -LiteralPath $Path)) { Write-Log "缓存目录不存在，跳过：$Path" 'SKIP'; return }
    $before = 0
    try {
        $m = Get-ChildItem -LiteralPath $Path -Recurse -Force -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum
        if ($m -and $m.Sum) { $before = [double]$m.Sum }
    } catch { }
    $scriptRoot = $PSScriptRoot
    Get-ChildItem -LiteralPath $Path -Force -ErrorAction SilentlyContinue | ForEach-Object {
        $full = $_.FullName
        if ($scriptRoot -and $full -and ($scriptRoot -like ($full + '*'))) { return }  # 不删脚本自身所在目录
        try { Remove-Item -LiteralPath $full -Recurse -Force -ErrorAction Stop } catch { }
    }
    $after = 0
    try {
        $m2 = Get-ChildItem -LiteralPath $Path -Recurse -Force -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum
        if ($m2 -and $m2.Sum) { $after = [double]$m2.Sum }
    } catch { }
    $freedMB = [math]::Round(($before - $after) / 1MB, 1)
    $leftMB = [math]::Round($after / 1MB, 1)
    Write-Log ("清理缓存 {0}：释放约 {1} MB，剩余 {2} MB（占用中的文件已跳过）" -f $Label, $freedMB, $leftMB) 'OK'
}

function Set-ServiceDisabled {
    param([Parameter(Mandatory = $true)][string]$Name)
    if ($WhatIfPreference) {
        Write-Log "[WhatIf] 禁用服务：$Name（StartupType = Disabled）"
        return
    }
    try {
        $svc = Get-CimInstance Win32_Service -Filter ("Name='{0}'" -f $Name) -ErrorAction SilentlyContinue
        if (-not $svc) { Write-Log "服务 $Name 不存在，跳过。" 'SKIP'; return }
        if ($svc.StartMode -eq 'Disabled') { Write-Log "已是 Disabled：$Name" 'OK'; return }
        try {
            Set-Service -Name $Name -StartupType Disabled -ErrorAction Stop
        } catch {
            $regPath = "HKLM:\SYSTEM\CurrentControlSet\Services\$Name"
            if (-not (Test-Path -LiteralPath $regPath)) { throw }
            New-ItemProperty -LiteralPath $regPath -Name 'Start' -Value 4 -PropertyType DWord -Force -ErrorAction Stop | Out-Null
        }
        Write-Log "已禁用服务：$Name" 'OK'
    } catch {
        Write-Log "禁用服务 $Name 失败：$($_.Exception.Message)" 'WARN'
    }
}

function Disable-UpdateServices {
    foreach ($s in @('wuauserv', 'UsoSvc', 'DoSvc')) { Set-ServiceDisabled -Name $s }
}

function New-SafeRestorePoint {
    if ($WhatIfPreference) {
        Write-Log '[WhatIf] 创建系统还原点 Before_OhMyClean_<日期>'
        return
    }
    $srKey = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore'
    $freqName = 'SystemRestorePointCreationFrequency'
    $hadFreq = $false
    $oldFreq = $null
    try {
        $old = Get-ItemProperty -LiteralPath $srKey -Name $freqName -ErrorAction Stop
        $hadFreq = $true
        $oldFreq = $old.$freqName
    } catch { }
    try {
        if (-not (Test-Path -LiteralPath $srKey)) { New-Item -Path $srKey -Force | Out-Null }
        New-ItemProperty -LiteralPath $srKey -Name $freqName -Value 0 -PropertyType DWord -Force -ErrorAction Stop | Out-Null
        Checkpoint-Computer -Description ('Before_OhMyClean_' + (Get-Date -Format 'yyyyMMdd_HHmm')) -RestorePointType 'MODIFY_SETTINGS' -ErrorAction Stop
        Write-Log '已创建系统还原点。' 'OK'
    } catch {
        Write-Log "创建系统还原点失败（将继续执行；请确认已开启系统保护）：$($_.Exception.Message)" 'WARN'
    } finally {
        try {
            if ($hadFreq) { Set-ItemProperty -LiteralPath $srKey -Name $freqName -Value $oldFreq -ErrorAction SilentlyContinue }
            else { Remove-ItemProperty -LiteralPath $srKey -Name $freqName -ErrorAction SilentlyContinue }
        } catch { }
    }
}

function New-BackupSet {
    if ($WhatIfPreference) {
        Write-Log '[WhatIf] 在桌面创建备份目录 OhMyClean_Backup_<时间>（appx / 服务 / 功能 / 环境变量 / 注册表 .reg）'
        return
    }
    if (-not $BackupDir) {
        $desktop = [Environment]::GetFolderPath('Desktop')
        $BackupDir = Join-Path $desktop ('OhMyClean_Backup_' + (Get-Date -Format 'yyyyMMdd_HHmmss'))
    }
    try { New-Item -ItemType Directory -Force -Path $BackupDir -ErrorAction Stop | Out-Null } catch {
        Write-Log "无法创建备份目录 $BackupDir：$($_.Exception.Message)" 'WARN'
        return
    }
    try { Get-AppxPackage -AllUsers -ErrorAction Stop | Select-Object Name, PackageFullName, Version | Export-Csv -LiteralPath (Join-Path $BackupDir 'appx_allusers_before.csv') -NoTypeInformation -Encoding UTF8 } catch { Write-Log "导出 appx(AllUsers) 失败：$($_.Exception.Message)" 'WARN' }
    try { Get-AppxProvisionedPackage -Online -ErrorAction Stop | Select-Object DisplayName, PackageName, Version | Export-Csv -LiteralPath (Join-Path $BackupDir 'appx_provisioned_before.csv') -NoTypeInformation -Encoding UTF8 } catch { Write-Log "导出 provisioned appx 失败：$($_.Exception.Message)" 'WARN' }
    try { Get-CimInstance Win32_Service -ErrorAction Stop | Select-Object Name, DisplayName, StartMode, State, StartName | Export-Csv -LiteralPath (Join-Path $BackupDir 'services_before.csv') -NoTypeInformation -Encoding UTF8 } catch { Write-Log "导出服务列表失败：$($_.Exception.Message)" 'WARN' }
    try { Get-WindowsOptionalFeature -Online -ErrorAction Stop | Select-Object FeatureName, State | Export-Csv -LiteralPath (Join-Path $BackupDir 'features_before.csv') -NoTypeInformation -Encoding UTF8 } catch { Write-Log "导出功能列表失败：$($_.Exception.Message)" 'WARN' }
    try { [Environment]::GetEnvironmentVariable('Path', 'Machine') | Set-Content -LiteralPath (Join-Path $BackupDir 'env_machine_path.txt') -Encoding UTF8 } catch { }
    try { [Environment]::GetEnvironmentVariable('Path', 'User') | Set-Content -LiteralPath (Join-Path $BackupDir 'env_user_path.txt') -Encoding UTF8 } catch { }
    $regKeys = @(
        'HKLM\SOFTWARE\Policies\Microsoft\Windows',
        'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection',
        'HKLM\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\location',
        'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced',
        'HKCU\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager',
        'HKCU\Software\Microsoft\Windows\CurrentVersion\Search',
        'HKCU\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo',
        'HKCU\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications',
        'HKCU\Software\Microsoft\InputPersonalization',
        'HKCU\Software\Microsoft\Personalization\Settings',
        'HKCU\Software\Microsoft\Siuf',
        'HKCU\Software\Microsoft\Windows\CurrentVersion\AppHost',
        'HKCU\Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement'
    )
    foreach ($k in $regKeys) {
        $safe = ($k -replace '[\\:]', '_')
        try { & reg.exe export $k (Join-Path $BackupDir ("reg_{0}.reg" -f $safe)) /y 2>$null | Out-Null } catch { }
    }
    Write-Log "备份已保存：$BackupDir" 'OK'
    $script:BackupDirUsed = $BackupDir
}

function Get-Win11DebloatScript {
    param([string]$Hint, [switch]$AllowDownload)
    if ($Hint) {
        if (Test-Path -LiteralPath $Hint -PathType Leaf) { return (Resolve-Path -LiteralPath $Hint).Path }
        $p = Join-Path $Hint 'Win11Debloat.ps1'
        if (Test-Path -LiteralPath $p) { return (Resolve-Path -LiteralPath $p).Path }
        Write-Log "Win11DebloatPath 无效：$Hint" 'WARN'
    }
    $roots = @(
        (Join-Path ([Environment]::GetFolderPath('Desktop')) 'Win11Debloat'),
        (Join-Path $env:USERPROFILE 'Desktop\Win11Debloat'),
        (Join-Path $env:USERPROFILE 'Downloads'),
        (Join-Path $env:USERPROFILE 'Win11Debloat'),
        (Split-Path -Parent $PSScriptRoot)
    )
    foreach ($root in $roots) {
        if (-not $root -or -not (Test-Path -LiteralPath $root)) { continue }
        $direct = Join-Path $root 'Win11Debloat.ps1'
        if (Test-Path -LiteralPath $direct) { return (Resolve-Path -LiteralPath $direct).Path }
        try {
            $found = Get-ChildItem -LiteralPath $root -Filter 'Win11Debloat.ps1' -Recurse -Depth 2 -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($found) { return $found.FullName }
        } catch { }
    }
    if (-not $AllowDownload) { return $null }
    if ($WhatIfPreference) {
        Write-Log '[WhatIf] 未找到本地 Win11Debloat.ps1；实际执行时会尝试从 GitHub 下载 2026.12.09 官方压缩包到 %TEMP%\OhMyClean4Win11-deps'
        return $null
    }
    try {
        $deps = Join-Path $env:TEMP 'OhMyClean4Win11-deps'
        if (-not (Test-Path -LiteralPath $deps)) { New-Item -ItemType Directory -Force -Path $deps | Out-Null }
        $zip = Join-Path $deps 'Win11Debloat-2026.12.09.zip'
        $url = 'https://github.com/Raphire/Win11Debloat/archive/refs/tags/2026.12.09.zip'
        Write-Log "下载 Win11Debloat：$url"
        try { [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12 } catch { }
        Invoke-WebRequest -Uri $url -OutFile $zip -UseBasicParsing -TimeoutSec 180 -ErrorAction Stop
        Expand-Archive -LiteralPath $zip -DestinationPath $deps -Force -ErrorAction Stop
        $found = Get-ChildItem -LiteralPath $deps -Filter 'Win11Debloat.ps1' -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($found) { return $found.FullName }
    } catch {
        Write-Log "下载 Win11Debloat 失败：$($_.Exception.Message)。请从 https://github.com/Raphire/Win11Debloat/releases 手动下载后，用 -Win11DebloatPath 指定 Win11Debloat.ps1。" 'ERROR'
    }
    return $null
}

function Invoke-Win11DebloatConfig {
    $config = Join-Path $PSScriptRoot 'win11debloat-config.json'
    if (-not (Test-Path -LiteralPath $config)) { Write-Log "找不到 Win11Debloat 配置：$config" 'ERROR'; return }
    if ($WhatIfPreference) {
        Write-Log ("[WhatIf] 运行 Win11Debloat：powershell.exe -NoProfile -ExecutionPolicy Bypass -File <Win11Debloat.ps1> -Config `"{0}`" -Silent（27 项 tweak）" -f $config)
        return
    }
    $script = Get-Win11DebloatScript -Hint $Win11DebloatPath -AllowDownload
    if (-not $script) { Write-Log '未找到可用的 Win11Debloat.ps1，已跳过 Win11Debloat。' 'WARN'; return }
    Write-Log "使用 Win11Debloat：$script"
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $script -Config $config -Silent 2>&1 | ForEach-Object { Write-Log ("  [Win11Debloat] " + "$_") }
    if ($LASTEXITCODE -eq 0) { Write-Log 'Win11Debloat 执行完成（退出码 0）。' 'OK' }
    else { Write-Log ("Win11Debloat 退出码非 0：{0}" -f $LASTEXITCODE) 'WARN' }
}

function Invoke-RemoveEdge {
    if ($WhatIfPreference) {
        Write-Log '[WhatIf] 移除 Microsoft Edge：powershell.exe -File <Win11Debloat.ps1> -ForceRemoveEdge -Silent'
        return
    }
    $script = Get-Win11DebloatScript -Hint $Win11DebloatPath -AllowDownload
    if (-not $script) { Write-Log '移除 Edge 需要 Win11Debloat.ps1，未找到。' 'WARN'; return }
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $script -ForceRemoveEdge -Silent 2>&1 | ForEach-Object { Write-Log ("  [Win11Debloat] " + "$_") }
    if ($LASTEXITCODE -eq 0) { Write-Log 'Edge 移除完成（退出码 0）。' 'OK' }
    else { Write-Log ("Edge 移除退出码非 0：{0}" -f $LASTEXITCODE) 'WARN' }
}

function Invoke-RemoveOneDrive {
    if ($WhatIfPreference) {
        Write-Log '[WhatIf] 卸载 OneDrive：停止进程 -> OneDriveSetup.exe /uninstall -> 删除残留目录'
        return
    }
    Get-Process -Name OneDrive -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
    $setup = Join-Path $env:SystemRoot 'SysWOW64\OneDriveSetup.exe'
    if (-not (Test-Path -LiteralPath $setup)) { $setup = Join-Path $env:SystemRoot 'System32\OneDriveSetup.exe' }
    if (Test-Path -LiteralPath $setup) {
        try { Start-Process -FilePath $setup -ArgumentList '/uninstall' -Wait -ErrorAction Stop; Write-Log '已调用 OneDriveSetup.exe /uninstall' 'OK' }
        catch { Write-Log "调用 OneDrive 卸载程序失败：$($_.Exception.Message)" 'WARN' }
    } else {
        Write-Log '未找到 OneDriveSetup.exe，跳过卸载程序，仅清理残留目录。' 'WARN'
    }
    foreach ($p in @((Join-Path $env:LOCALAPPDATA 'Microsoft\OneDrive'), (Join-Path $env:ProgramFiles 'Microsoft OneDrive'))) {
        if (Test-Path -LiteralPath $p) {
            try { Remove-Item -LiteralPath $p -Recurse -Force -ErrorAction Stop; Write-Log "已删除目录：$p" 'OK' }
            catch { Write-Log "删除目录失败（可能仍被占用）：$p — $($_.Exception.Message)" 'WARN' }
        }
    }
}

# ============================== 主流程 ==============================

$opts = @()
if ($Default) { $opts += 'Default' }
if ($Include.Count -gt 0) { $opts += ('Include=' + ($Include -join ',')) }
if ($Exclude.Count -gt 0) { $opts += ('Exclude=' + ($Exclude -join ',')) }
if ($PostReboot) { $opts += 'PostReboot' }
if ($WithWin11Debloat) { $opts += 'WithWin11Debloat' }
if ($KeepWindowsUpdate) { $opts += 'KeepWindowsUpdate' }

Write-Host ''
Write-Host '============================================================' -ForegroundColor Cyan
Write-Host '  OhMyClean4Win11 - Windows 11 cleanup (safe / reversible)' -ForegroundColor Cyan
Write-Host '============================================================' -ForegroundColor Cyan

if ($opts.Count -eq 0) {
    Write-Host '未指定操作。常用用法：'
    Write-Host '  -Default                           应用默认项（已实测精简清单）'
    Write-Host '  -Default -WithWin11Debloat         默认项 + Win11Debloat 27 项 tweak'
    Write-Host '  -Default -Exclude wsl-hyperv       默认项但保留 WSL / Hyper-V / 容器'
    Write-Host '  -Include edge,winre                只应用可选项'
    Write-Host '  -PostReboot                        重启后执行 DISM StartComponentCleanup'
    Write-Host '  -Default -WhatIf                   干跑，只打印计划'
    Write-Host '默认项反选 ID（-Exclude）：wsl-hyperv, camera, print-pdf, windows-update, cache'
    Write-Host '可选项 ID（-Include）：edge, onedrive, winre, old-drivers, winsxs-reset-base, services, smartscreen, notification-suggestions, uwp-extra, disable-updates'
    exit 0
}

$bad = @($Include | Where-Object { $ValidInclude -notcontains $_ })
if ($bad.Count -gt 0) {
    Write-Host ("无效的 -Include 值：{0}。可选：{1}" -f ($bad -join ', '), ($ValidInclude -join ', ')) -ForegroundColor Red
    exit 2
}
$badExclude = @($Exclude | Where-Object { $ValidExclude -notcontains $_ })
if ($badExclude.Count -gt 0) {
    Write-Host ("无效的 -Exclude 值：{0}。可选：{1}" -f ($badExclude -join ', '), ($ValidExclude -join ', ')) -ForegroundColor Red
    exit 2
}

Initialize-Log
$build = [Environment]::OSVersion.Version.Build
Write-Log ("系统：{0} | Build {1} | PowerShell {2} | 管理员={3} | 干跑={4}" -f ([Environment]::OSVersion.VersionString), $build, $PSVersionTable.PSVersion.ToString(), (Test-IsAdmin), $WhatIfPreference)
Write-Log ("操作：{0}" -f ($opts -join ' '))
if ($script:LogFile) { Write-Log ("日志：{0}" -f $script:LogFile) }

if ($build -lt 22000) {
    Write-Log ("仅支持 Windows 11（Build 22000+），当前 Build {0}。" -f $build) 'ERROR'
    exit 1
}

$isAdmin = Test-IsAdmin
if (-not $isAdmin -and -not $WhatIfPreference) {
    Write-Log '需要以管理员身份运行 Windows PowerShell（或加 -WhatIf 干跑）。' 'ERROR'
    exit 1
}

# ---------- 重启后收尾模式 ----------
if ($PostReboot) {
    Write-Log '=== 重启后收尾：DISM StartComponentCleanup ==='
    $pending1 = Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending'
    $pending2 = Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired'
    if ($pending1 -or $pending2) {
        Write-Log '检测到仍有挂起的重启/更新操作：DISM 可能报 0x800f0806。建议再重启一次后重跑 -PostReboot。' 'WARN'
    }
    $dismArgs = @('/Online', '/Cleanup-Image', '/StartComponentCleanup')
    $useResetBase = ($Include -contains 'winsxs-reset-base')
    if ($useResetBase) { $dismArgs += '/ResetBase' }
    if ($WhatIfPreference) {
        Write-Log ("[WhatIf] dism.exe {0}" -f ($dismArgs -join ' '))
    } else {
        Write-Log ("执行：dism.exe {0}" -f ($dismArgs -join ' '))
        & dism.exe @dismArgs
        $dismCode = $LASTEXITCODE
        if ($dismCode -eq 0 -or $dismCode -eq 3010) {
            Write-Log ("DISM 执行成功，退出码：{0}（0=成功，3010=需重启）" -f $dismCode) 'OK'
        } else {
            Write-Log ("DISM 执行失败，退出码：{0}（常见：-2146498554 / 0x800f0806 表示仍有挂起操作需先重启）" -f $dismCode) 'ERROR'
        }
        try { & reagentc.exe /info | ForEach-Object { Write-Log ("  [reagentc] " + $_) } } catch { }
    }
    Write-Log ("完成：OK={0} WARN={1} ERROR={2} SKIP={3}" -f $script:Stats.OK, $script:Stats.WARN, $script:Stats.ERROR, $script:Stats.SKIP)
    if ($script:Stats.ERROR -gt 0) { exit 1 }
    exit 0
}

# ---------- 执行前确认（非 WhatIf） ----------
if (-not $WhatIfPreference) {
    if (-not $PSCmdlet.ShouldProcess('本机 Windows 11', '执行 OhMyClean4Win11 精简')) { exit 0 }
}

# ---------- 还原点 + 备份 ----------
if (-not $SkipRestorePoint) { New-SafeRestorePoint } else { Write-Log '已跳过系统还原点（-SkipRestorePoint）。' 'WARN' }
New-BackupSet

# ---------- 默认项 ----------
if ($Default) {
    Write-Log '=== 默认项 1/5：移除预置/用户系统应用（默认 6 个） ==='
    $defaultApps = @(
        'Microsoft.MicrosoftPCManager',
        'Microsoft.GetHelp',
        'MicrosoftWindows.CrossDevice',
        'Microsoft.Edge.GameAssist',
        'Microsoft.StorePurchaseApp'
    )
    if ($Exclude -contains 'camera') {
        Write-Log '已按 -Exclude camera 保留 Microsoft.WindowsCamera。' 'SKIP'
    } else {
        $defaultApps += 'Microsoft.WindowsCamera'
    }
    foreach ($app in $defaultApps) {
        Remove-ProvisionedAndUserApp -Name $app
    }

    Write-Log '=== 默认项 2/5：关闭并移除 Windows 可选功能载荷（默认 29 个） ==='
    $virtFeatures = @(
        'Microsoft-Hyper-V-Hypervisor', 'Microsoft-Hyper-V-Services',
        'Microsoft-Hyper-V-Management-Clients', 'Microsoft-Hyper-V-Management-PowerShell',
        'Microsoft-Hyper-V-All', 'Microsoft-Hyper-V',
        'Microsoft-Windows-Subsystem-Linux', 'VirtualMachinePlatform',
        'Containers-DisposableClientVM', 'Containers-HNS', 'Containers-SDN',
        'Containers-Server-For-Application-Guard', 'Containers'
    )
    $pdfFeatures = @('Printing-PrintToPDFServices-Features', 'Printing-XPSServices-Features')
    $features = @(
        'TelnetClient', 'TFTP', 'WorkFolders-Client',
        'SMB1Protocol-Client', 'SMB1Protocol-Server', 'SMB1Protocol-Deprecation', 'SMB1Protocol',
        'LegacyComponents', 'IIS-LegacyScripts', 'IIS-WMICompatibility',
        'WindowsMediaPlayer',
        'Printing-Foundation-LPDPrintService', 'Printing-Foundation-LPRPortMonitor',
        'Windows-Defender-Default-Definitions'
    )
    if ($Exclude -contains 'wsl-hyperv') {
        Write-Log '已按 -Exclude wsl-hyperv 保留 WSL / Hyper-V / VirtualMachinePlatform / 容器（13 项功能）。' 'SKIP'
    } else {
        $features += $virtFeatures
    }
    if ($Exclude -contains 'print-pdf') {
        Write-Log '已按 -Exclude print-pdf 保留 Print to PDF / XPS（2 项功能）。' 'SKIP'
    } else {
        $features += $pdfFeatures
    }
    foreach ($f in $features) { Disable-FeatureSafe -Name $f }

    Write-Log '=== 默认项 3/5：隐私相关注册表（16 条） ==='
    Set-RegValue -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo' -Name 'Enabled' -Value 0 -Type DWord
    Set-RegValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AdvertisingInfo' -Name 'DisabledByGroupPolicy' -Value 1 -Type DWord
    Set-RegValue -Path 'HKCU:\Software\Microsoft\InputPersonalization' -Name 'RestrictImplicitTextCollection' -Value 1 -Type DWord
    Set-RegValue -Path 'HKCU:\Software\Microsoft\InputPersonalization' -Name 'RestrictImplicitInkCollection' -Value 1 -Type DWord
    Set-RegValue -Path 'HKCU:\Software\Microsoft\InputPersonalization' -Name 'HarvestContacts' -Value 0 -Type DWord
    Set-RegValue -Path 'HKCU:\Software\Microsoft\InputPersonalization\TrainedDataStore' -Name 'HarvestContacts' -Value 0 -Type DWord
    Set-RegValue -Path 'HKCU:\Software\Microsoft\Personalization\Settings' -Name 'AcceptedPrivacyPolicy' -Value 0 -Type DWord
    Set-RegValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' -Name 'EnableActivityFeed' -Value 0 -Type DWord
    Set-RegValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' -Name 'PublishUserActivities' -Value 0 -Type DWord
    Set-RegValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' -Name 'UploadUserActivities' -Value 0 -Type DWord
    Set-RegValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors' -Name 'DisableLocation' -Value 1 -Type DWord
    Set-RegValue -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\location' -Name 'Value' -Value 'Deny' -Type String
    Set-RegValue -Path 'HKCU:\Software\Microsoft\Siuf\Rules' -Name 'NumberOfSIUFInPeriod' -Value 0 -Type DWord
    Set-RegValue -Path 'HKCU:\Software\Microsoft\Siuf\Rules' -Name 'PeriodInNanoSeconds' -Value 0 -Type DWord
    Set-RegValue -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications' -Name 'GlobalUserDisabled' -Value 1 -Type DWord
    Set-RegValue -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search' -Name 'BackgroundAppGlobalToggle' -Value 0 -Type DWord -BestEffort

    Write-Log '=== 默认项 4/5：清理缓存（占用中的文件会跳过） ==='
    if ($Exclude -contains 'cache') {
        Write-Log '已按 -Exclude cache 跳过缓存清理。' 'SKIP'
    } else {
        Clear-CacheDir -Path (Join-Path $env:LOCALAPPDATA 'Temp') -Label '用户 Temp'
        Clear-CacheDir -Path (Join-Path $env:SystemRoot 'Temp') -Label 'Windows Temp'
        Clear-CacheDir -Path (Join-Path $env:SystemRoot 'SoftwareDistribution\Download') -Label 'Windows Update 缓存'
    }

    Write-Log '=== 默认项 5/5：Windows 更新服务 ==='
    $keepWu = $KeepWindowsUpdate -or ($Exclude -contains 'windows-update')
    $disableUpdates = ($Include -contains 'disable-updates') -or (-not $keepWu)
    if ($disableUpdates) { Disable-UpdateServices } else { Write-Log '已按 -KeepWindowsUpdate / -Exclude windows-update 跳过禁用 Windows 更新服务。' 'SKIP' }
}

# ---------- Win11Debloat ----------
if ($WithWin11Debloat) {
    Write-Log '=== Win11Debloat 自定义 27 项 tweak ==='
    Invoke-Win11DebloatConfig
}

# ---------- 可选项 ----------
if ($Include.Count -gt 0) {
    Write-Log ('=== 可选项：{0} ===' -f ($Include -join ', '))

    if ($Include -contains 'smartscreen') {
        Set-RegValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' -Name 'EnableSmartScreen' -Value 0 -Type DWord
        Set-RegValue -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\AppHost' -Name 'EnableWebContentEvaluation' -Value 0 -Type DWord
    }

    if ($Include -contains 'notification-suggestions') {
        $cdm = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
        foreach ($n in @('SubscribedContent-338389Enabled', 'SubscribedContent-338388Enabled', 'SubscribedContent-353694Enabled', 'SubscribedContent-353696Enabled', 'SilentInstalledAppsEnabled', 'SystemPaneSuggestionsEnabled', 'SoftLandingEnabled')) {
            Set-RegValue -Path $cdm -Name $n -Value 0 -Type DWord
        }
        Set-RegValue -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement' -Name 'ScoobeSystemSettingEnabled' -Value 0 -Type DWord
    }

    if ($Include -contains 'services') {
        foreach ($s in @('SysMain', 'WSearch', 'TermService', 'SessionEnv', 'UmRdpService', 'PushToInstall', 'RemoteRegistry', 'MapsBroker', 'RetailDemo')) {
            Set-ServiceDisabled -Name $s
        }
    }

    if ($Include -contains 'uwp-extra') {
        foreach ($app in @(
                'Microsoft.BingWeather', 'Microsoft.BingNews', 'Microsoft.MicrosoftSolitaireCollection',
                'Microsoft.People', 'Microsoft.WindowsMaps', 'Microsoft.ZuneMusic', 'Microsoft.ZuneVideo',
                'Microsoft.GamingApp', 'Microsoft.XboxApp', 'Microsoft.XboxGamingOverlay',
                'Microsoft.XboxGameOverlay', 'Microsoft.XboxIdentityProvider', 'Microsoft.XboxSpeechToTextOverlay',
                'Microsoft.Xbox.TCUI')) {
            Remove-ProvisionedAndUserApp -Name $app
        }
    }

    if ($Include -contains 'winre') {
        if ($WhatIfPreference) {
            Write-Log '[WhatIf] 禁用 Windows RE：reagentc /disable'
        } else {
            Write-Log '禁用 Windows RE：reagentc /disable'
            & reagentc.exe /disable
            if ($LASTEXITCODE -eq 0) { Write-Log 'reagentc /disable 执行成功（退出码 0）。' 'OK' }
            else { Write-Log ("reagentc /disable 退出码非 0：{0}" -f $LASTEXITCODE) 'WARN' }
        }
    }

    if ($Include -contains 'disable-updates' -and -not $Default) {
        Disable-UpdateServices
    }

    if ($Include -contains 'onedrive') { Invoke-RemoveOneDrive }

    if ($Include -contains 'edge') { Invoke-RemoveEdge }

    if ($Include -contains 'old-drivers') {
        if ($WhatIfPreference) {
            Write-Log '[WhatIf] 列出第三方驱动（pnputil /enum-drivers），保存到备份目录 pnputil_drivers.txt（只读，不删除）'
        } else {
            try {
                $out = & pnputil.exe /enum-drivers 2>&1 | Out-String
                $destDir = $env:TEMP
                if ($script:BackupDirUsed) { $destDir = $script:BackupDirUsed }
                $dest = Join-Path $destDir 'pnputil_drivers.txt'
                $out | Set-Content -LiteralPath $dest -Encoding UTF8
                Write-Log "已列出驱动并保存：$dest（人工确认后用 pnputil /delete-driver oemXX.inf /uninstall /force 删除）" 'OK'
            } catch { Write-Log "pnputil 执行失败：$($_.Exception.Message)" 'WARN' }
        }
    }

    if ($Include -contains 'winsxs-reset-base') {
        Write-Log 'winsxs-reset-base 需要在重启后用 -PostReboot -Include winsxs-reset-base 执行（DISM /StartComponentCleanup /ResetBase），本次不直接运行。' 'INFO'
        if ($WhatIfPreference) { Write-Log '[WhatIf] dism.exe /Online /Cleanup-Image /StartComponentCleanup /ResetBase（重启后）' }
    }
}

# ---------- 汇总 ----------
$pendingReboot = Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending'
Write-Log ('完成：OK={0} WARN={1} ERROR={2} SKIP={3}' -f $script:Stats.OK, $script:Stats.WARN, $script:Stats.ERROR, $script:Stats.SKIP)
if ($script:BackupDirUsed) { Write-Log ('备份目录：{0}' -f $script:BackupDirUsed) }
if ($WhatIfPreference) {
    Write-Log '[WhatIf] 干跑结束：未对系统做任何改动。'
} elseif ($pendingReboot) {
    Write-Log '检测到挂起的重启操作（CBS RebootPending）：请重启 Windows，然后运行 -PostReboot 完成功能载荷移除与 DISM 组件清理。' 'WARN'
}
if ($script:Stats.ERROR -gt 0) { exit 1 }
exit 0
