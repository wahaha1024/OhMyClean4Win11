#Requires -Version 5.1
<#
.SYNOPSIS
OhMyClean4Win11 验收脚本（只读，不改动系统）。

.DESCRIPTION
检查默认精简项是否生效、保护项（Windows Hello / 指纹等）是否完好，
并汇报可选项、杀软与待重启状态。退出码：0 = 无 FAIL；1 = 存在 FAIL。

.PARAMETER WithoutWin11Debloat
未运行 -WithWin11Debloat 时跳过 9 项 Win11Debloat 注册表硬性 FAIL 检查（改为 INFO）。

.PARAMETER Exclude
与主脚本一致的反选项（如 wsl-hyperv,camera,print-pdf），避免已按需保留的项误报 FAIL。

.PARAMETER Json
输出结构化 JSON（便于 AI Agent / 脚本自动解析），不打印彩色文本。

.EXAMPLE
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Test-OhMyClean4Win11.ps1

.EXAMPLE
powershell -NoProfile -ExecutionPolicy Bypass -File .\scripts\Test-OhMyClean4Win11.ps1 -WithoutWin11Debloat -Exclude wsl-hyperv -Json
#>
[CmdletBinding()]
param(
    [switch]$WithoutWin11Debloat,
    [string[]]$Exclude = @(),
    [switch]$Json
)

$Exclude = @($Exclude | ForEach-Object { ($_ -split ',') } | ForEach-Object { $_.Trim().ToLowerInvariant() } | Where-Object { $_ } | Select-Object -Unique)

$script:Pass = 0
$script:Fail = 0
$script:Warn = 0
$script:Info = 0
$script:Items = New-Object System.Collections.ArrayList

function Add-Result {
    param(
        [ValidateSet('PASS', 'FAIL', 'WARN', 'INFO')][string]$Status,
        [Parameter(Mandatory = $true)][string]$Message,
        [string]$Category = 'general'
    )
    [void]$script:Items.Add([pscustomobject]@{ status = $Status; category = $Category; message = $Message })
    switch ($Status) {
        'PASS' { $script:Pass++; if (-not $Json) { Write-Host ("[PASS] {0}" -f $Message) -ForegroundColor Green } }
        'FAIL' { $script:Fail++; if (-not $Json) { Write-Host ("[FAIL] {0}" -f $Message) -ForegroundColor Red } }
        'WARN' { $script:Warn++; if (-not $Json) { Write-Host ("[WARN] {0}" -f $Message) -ForegroundColor Yellow } }
        'INFO' { $script:Info++; if (-not $Json) { Write-Host ("[INFO] {0}" -f $Message) -ForegroundColor Cyan } }
    }
}

function Write-Section {
    param([string]$Title)
    if (-not $Json) {
        Write-Host ''
        Write-Host ("--- {0} ---" -f $Title) -ForegroundColor White
    }
}

function Test-IsAdmin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $p = New-Object Security.Principal.WindowsPrincipal($id)
    return $p.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Get-RegValueRaw {
    param([string]$Path, [string]$Name)
    try {
        $item = Get-ItemProperty -LiteralPath $Path -Name $Name -ErrorAction Stop
        return $item.$Name
    } catch { return $null }
}

if (-not $Json) {
    Write-Host ''
    Write-Host '============================================================' -ForegroundColor Cyan
    Write-Host '  OhMyClean4Win11 - verification (read-only)' -ForegroundColor Cyan
    Write-Host '============================================================' -ForegroundColor Cyan
}

# ---------- 1. 系统与安全软件 ----------
$os = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue
$build = [Environment]::OSVersion.Version.Build
$isAdmin = Test-IsAdmin
Add-Result INFO ("系统：{0} | Build {1} | PowerShell {2} | 管理员={3}" -f $os.Caption, $build, $PSVersionTable.PSVersion.ToString(), $isAdmin) 'system'
if ($build -ge 22000) { Add-Result PASS 'Windows 11（Build >= 22000）' 'system' } else { Add-Result FAIL ("非 Windows 11（Build {0}）" -f $build) 'system' }

$thirdPartyAV = @()
$avNames = @()
try {
    $avList = @(Get-CimInstance -Namespace 'root\SecurityCenter2' -ClassName 'AntiVirusProduct' -ErrorAction Stop)
    $avNames = @($avList | ForEach-Object { $_.displayName } | Where-Object { $_ })
} catch {
    Add-Result INFO '无法查询 SecurityCenter2 安全软件列表（非关键）' 'security'
}
$thirdPartyAV = @($avNames | Where-Object { $_ -notmatch 'Windows Defender|Microsoft Defender' })
if ($thirdPartyAV.Count -eq 0) {
    # 有些第三方杀软（如火绒）不注册到 SecurityCenter2，补充按进程名探测
    $avProcs = @{
        'HipsDaemon' = '火绒'; 'HipsTray' = '火绒'; 'wsctrlsvc' = '火绒'
        '360tray' = '360安全卫士'; 'ZhuDongFangYu' = '360安全卫士'; '360sd' = '360杀毒'
        'QQPCTray' = '腾讯电脑管家'; 'QQPCRTP' = '腾讯电脑管家'
        'kxetray' = '金山毒霸'; 'kavstart' = '金山毒霸'
        'avp' = 'Kaspersky'; 'avpui' = 'Kaspersky'; 'ekrn' = 'ESET'; 'egui' = 'ESET'
    }
    try {
        $running = @(Get-Process -ErrorAction SilentlyContinue | Select-Object -ExpandProperty ProcessName -Unique)
        $found = @($running | Where-Object { $avProcs.ContainsKey($_) } | ForEach-Object { $avProcs[$_] } | Select-Object -Unique)
        if ($found.Count -gt 0) { $thirdPartyAV = @($found) }
    } catch { }
}
if ($avNames.Count -gt 0 -or $thirdPartyAV.Count -gt 0) {
    $allAV = @($avNames + $thirdPartyAV | Select-Object -Unique)
    Add-Result INFO ("安全软件：{0}（第三方杀软={1}）" -f ($allAV -join '; '), ($thirdPartyAV.Count -gt 0)) 'security'
}

# ---------- 2. 注册表（9 项 Win11Debloat 验证键 + 14 项隐私键 + 2 项定位保持开启检查 = 25 项） ----------
Write-Section '注册表'
$regChecks = @(
    @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection'; Name = 'AllowTelemetry'; Expect = '0'; Label = '遥测 AllowTelemetry=0'; Group = 'win11debloat' },
    @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'ShowCopilotButton'; Expect = '0'; Label = 'Copilot 按钮关闭'; Group = 'win11debloat' },
    @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'TaskbarDa'; Expect = '0'; Label = '小组件任务栏按钮关闭'; Group = 'win11debloat' },
    @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'TaskbarMn'; Expect = '0'; Label = '任务栏聊天按钮关闭'; Group = 'win11debloat' },
    @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'Start_IrisRecommendations'; Expect = '0'; Label = '开始菜单推荐关闭'; Group = 'win11debloat' },
    @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'; Name = 'HideFileExt'; Expect = '0'; Label = '显示文件扩展名'; Group = 'win11debloat' },
    @{ Path = 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power'; Name = 'HiberbootEnabled'; Expect = '0'; Label = '快速启动关闭'; Group = 'win11debloat' },
    @{ Path = 'HKCU:\Software\Policies\Microsoft\Windows\Explorer'; Name = 'DisableSearchBoxSuggestions'; Expect = '1'; Label = '搜索框建议关闭'; Group = 'win11debloat' },
    @{ Path = 'HKCU:\Software\Policies\Microsoft\Windows\WindowsAI'; Name = 'DisableAIDataAnalysis'; Expect = '1'; Label = 'Windows AI 数据分析关闭'; Group = 'win11debloat' },
    @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo'; Name = 'Enabled'; Expect = '0'; Label = '广告 ID 关闭'; Group = 'default' },
    @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\AdvertisingInfo'; Name = 'DisabledByGroupPolicy'; Expect = '1'; Label = '广告 ID 策略禁用'; Group = 'default' },
    @{ Path = 'HKCU:\Software\Microsoft\InputPersonalization'; Name = 'RestrictImplicitTextCollection'; Expect = '1'; Label = '输入个性化：限制文本收集'; Group = 'default' },
    @{ Path = 'HKCU:\Software\Microsoft\InputPersonalization'; Name = 'RestrictImplicitInkCollection'; Expect = '1'; Label = '输入个性化：限制笔迹收集'; Group = 'default' },
    @{ Path = 'HKCU:\Software\Microsoft\InputPersonalization'; Name = 'HarvestContacts'; Expect = '0'; Label = '输入个性化：不收集联系人'; Group = 'default' },
    @{ Path = 'HKCU:\Software\Microsoft\InputPersonalization\TrainedDataStore'; Name = 'HarvestContacts'; Expect = '0'; Label = '输入个性化：训练数据不收集联系人'; Group = 'default' },
    @{ Path = 'HKCU:\Software\Microsoft\Personalization\Settings'; Name = 'AcceptedPrivacyPolicy'; Expect = '0'; Label = '个性化隐私策略未接受'; Group = 'default' },
    @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'EnableActivityFeed'; Expect = '0'; Label = '活动源关闭（策略）'; Group = 'default' },
    @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'PublishUserActivities'; Expect = '0'; Label = '不发布用户活动'; Group = 'default' },
    @{ Path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System'; Name = 'UploadUserActivities'; Expect = '0'; Label = '不上传用户活动'; Group = 'default' },
    @{ Path = 'HKCU:\Software\Microsoft\Siuf\Rules'; Name = 'NumberOfSIUFInPeriod'; Expect = '0'; Label = '反馈频率 0'; Group = 'default' },
    @{ Path = 'HKCU:\Software\Microsoft\Siuf\Rules'; Name = 'PeriodInNanoSeconds'; Expect = '0'; Label = '反馈周期 0'; Group = 'default' },
    @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\BackgroundAccessApplications'; Name = 'GlobalUserDisabled'; Expect = '1'; Label = '后台应用全局关闭'; Group = 'default' },
    @{ Path = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search'; Name = 'BackgroundAppGlobalToggle'; Expect = '0'; Label = '搜索后台应用关闭（尽力项）'; Group = 'default'; Soft = $true }
)
foreach ($c in $regChecks) {
    $v = Get-RegValueRaw -Path $c.Path -Name $c.Name
    $isSoft = $c.ContainsKey('Soft')
    $isSkippedGroup = ($WithoutWin11Debloat -and $c.Group -eq 'win11debloat')
    if ($isSkippedGroup) {
        Add-Result INFO ("已跳过 Win11Debloat 项（-WithoutWin11Debloat）：{0}（当前={1}）" -f $c.Label, $(if ($null -eq $v) { '未设置' } else { $v })) 'registry'
        continue
    }
    if ($null -eq $v) {
        if ($isSoft) { Add-Result WARN ("{0}：未设置（{1}\{2}）" -f $c.Label, $c.Path, $c.Name) 'registry' }
        else { Add-Result FAIL ("{0}：缺失（{1}\{2}）" -f $c.Label, $c.Path, $c.Name) 'registry' }
        continue
    }
    if (("$v" -eq $c.Expect)) {
        Add-Result PASS ("{0}：= {1}" -f $c.Label, $v) 'registry'
    } elseif ($isSoft) {
        Add-Result WARN ("{0}：= {1}，期望 {2}（权限限制可忽略）" -f $c.Label, $v, $c.Expect) 'registry'
    } else {
        Add-Result FAIL ("{0}：= {1}，期望 {2}" -f $c.Label, $v, $c.Expect) 'registry'
    }
}

# 定位默认保持开启：不应存在禁用策略，权限也不应为 Deny
$locPolicy = Get-RegValueRaw -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors' -Name 'DisableLocation'
if ("$locPolicy" -eq '1') {
    Add-Result FAIL '位置保持开启：DisableLocation = 1（策略禁用了定位）' 'registry'
} else {
    Add-Result PASS ("位置保持开启：DisableLocation = {0}" -f $(if ($null -eq $locPolicy) { '未设置' } else { $locPolicy })) 'registry'
}
$locConsent = Get-RegValueRaw -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\location' -Name 'Value'
if ("$locConsent" -eq 'Deny') {
    Add-Result FAIL '位置保持开启：位置权限 = Deny' 'registry'
} else {
    Add-Result PASS ("位置保持开启：位置权限 = {0}" -f $(if ($null -eq $locConsent) { '未设置' } else { $locConsent })) 'registry'
}

# ---------- 3. 应用 ----------
Write-Section '应用'
$removedApps = @(
    'Microsoft.MicrosoftPCManager', 'Microsoft.GetHelp', 'MicrosoftWindows.CrossDevice',
    'Microsoft.Edge.GameAssist', 'Microsoft.StorePurchaseApp'
)
if ($Exclude -contains 'camera') {
    Add-Result INFO '已按 -Exclude camera 跳过 Microsoft.WindowsCamera 移除检查' 'apps'
} else {
    $removedApps += 'Microsoft.WindowsCamera'
}
foreach ($a in $removedApps) {
    $prov = @(Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -eq $a })
    if ($isAdmin) { $user = @(Get-AppxPackage -AllUsers -Name $a -ErrorAction SilentlyContinue) }
    else { $user = @(Get-AppxPackage -Name $a -ErrorAction SilentlyContinue) }
    if ($prov.Count -eq 0 -and $user.Count -eq 0) { Add-Result PASS ("已移除：{0}" -f $a) 'apps' }
    else { Add-Result FAIL ("仍存在：{0}（provisioned={1}, installed={2}）" -f $a, $prov.Count, $user.Count) 'apps' }
}

$retainedApps = @(
    'Microsoft.WindowsStore', 'Microsoft.Windows.Photos', 'Microsoft.WindowsTerminal',
    'Microsoft.WindowsNotepad', 'Microsoft.WindowsCalculator', 'Microsoft.Paint',
    'Microsoft.ScreenSketch', 'Microsoft.DesktopAppInstaller'
)
foreach ($a in $retainedApps) {
    $p = @(Get-AppxPackage -Name $a -ErrorAction SilentlyContinue)
    if ($p.Count -gt 0) { Add-Result PASS ("保留应用存在：{0}" -f $a) }
    else { Add-Result WARN ("保留应用未找到（如为可选移除可忽略）：{0}" -f $a) }
}
if (Test-Path 'C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe') { Add-Result PASS '保留：Microsoft Edge 可执行文件存在' } else { Add-Result WARN 'Microsoft Edge 不存在（若选择了 edge 可忽略）' }
if (Test-Path 'C:\Program Files\Microsoft OneDrive\OneDrive.exe') { Add-Result PASS '保留：OneDrive 可执行文件存在' } else { Add-Result WARN 'OneDrive 不存在（若选择了 onedrive 可忽略）' }

# ---------- 4. Windows 功能 ----------
Write-Section 'Windows 可选功能'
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
    Add-Result INFO '已按 -Exclude wsl-hyperv 跳过 WSL / Hyper-V / 容器功能检查（13 项）' 'features'
} else {
    $features += $virtFeatures
}
if ($Exclude -contains 'print-pdf') {
    Add-Result INFO '已按 -Exclude print-pdf 跳过 Print to PDF / XPS 功能检查（2 项）' 'features'
} else {
    $features += $pdfFeatures
}
$featureFail = 0
$payloadRemoved = 0
$featureFailNames = @()
foreach ($name in $features) {
    try { $f = Get-WindowsOptionalFeature -Online -FeatureName $name -ErrorAction Stop } catch { continue }
    if ($f.State -eq 'DisabledWithPayloadRemoved') { $payloadRemoved++ }
    if ($f.State -eq 'Enabled') { $featureFail++; $featureFailNames += $name }
}
if ($featureFail -eq 0) {
    Add-Result PASS ("{0} 个目标功能均未启用（其中已 DisabledWithPayloadRemoved：{1} 个）" -f $features.Count, $payloadRemoved) 'features'
} else {
    Add-Result FAIL ("以下目标功能仍为 Enabled：{0}" -f ($featureFailNames -join ', ')) 'features'
}
foreach ($keep in @('MediaPlayback', 'Printing-Foundation-Features', 'Printing-Foundation-InternetPrinting-Client', 'SmbDirect')) {
    try {
        $kf = Get-WindowsOptionalFeature -Online -FeatureName $keep -ErrorAction Stop
        if ($kf.State -eq 'DisabledWithPayloadRemoved') { Add-Result WARN ("保留功能载荷已被移除：{0}" -f $keep) }
        else { Add-Result INFO ("保留功能 {0} = {1}" -f $keep, $kf.State) }
    } catch { }
}

# ---------- 5. 服务 / Windows Hello / 指纹 ----------
Write-Section '服务与 Windows Hello / 指纹'
$protectedServices = @('WbioSrvc', 'NgcSvc', 'NgcCtnrSvc', 'KeyIso', 'VaultSvc', 'SamSs')
foreach ($s in $protectedServices) {
    $svc = Get-CimInstance Win32_Service -Filter ("Name='{0}'" -f $s) -ErrorAction SilentlyContinue
    if (-not $svc) { Add-Result FAIL ("Windows Hello 相关服务缺失：{0}" -f $s) }
    elseif ($svc.StartMode -eq 'Disabled') { Add-Result FAIL ("Windows Hello 相关服务被禁用：{0}" -f $s) }
    else { Add-Result PASS ("Windows Hello 服务正常：{0} = {1}/{2}" -f $s, $svc.StartMode, $svc.State) }
}

$bioFiles = @(Get-ChildItem -LiteralPath (Join-Path $env:SystemRoot 'System32\WinBioDatabase') -Filter '*.DAT' -ErrorAction SilentlyContinue)
if ($bioFiles.Count -gt 0) { Add-Result PASS ("WinBioDatabase 数据文件存在：{0} 个" -f $bioFiles.Count) }
else { Add-Result WARN 'WinBioDatabase 无 .DAT 文件（若本机未录入指纹可忽略）' }

$bioPolicy = Get-RegValueRaw -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Biometrics' -Name 'Enabled'
if ($null -ne $bioPolicy -and "$bioPolicy" -eq '0') { Add-Result FAIL '组策略禁用了 Biometrics（Enabled=0）' }
else { Add-Result PASS '无禁用 Biometrics 的组策略' }

try {
    $devices = @(Get-PnpDevice -Class Biometric -ErrorAction Stop)
    if ($devices.Count -eq 0) { Add-Result INFO '未检测到 Biometric 类设备' }
    else {
        $badDev = @($devices | Where-Object { $_.Status -ne 'OK' })
        if ($badDev.Count -eq 0) { Add-Result PASS ("Biometric 设备状态正常：{0}" -f (($devices | ForEach-Object { $_.FriendlyName }) -join '; ')) }
        else { Add-Result WARN ("Biometric 设备状态异常：{0}" -f (($badDev | ForEach-Object { "$($_.FriendlyName)=$($_.Status)" }) -join '; ')) }
    }
} catch { Add-Result INFO 'Get-PnpDevice 不可用，跳过 Biometric 设备检查' }

Write-Section '其他服务（仅供参考）'
foreach ($s in @('wuauserv', 'UsoSvc', 'DoSvc', 'Spooler', 'GraphicsPerfSvc', 'SysMain', 'WSearch', 'bthserv')) {
    $svc = Get-CimInstance Win32_Service -Filter ("Name='{0}'" -f $s) -ErrorAction SilentlyContinue
    if ($svc) { Add-Result INFO ("服务 {0} = {1}/{2}" -f $s, $svc.StartMode, $svc.State) }
}

# ---------- 6. 重启状态 / 磁盘 / 日志 ----------
Write-Section '重启状态 / 磁盘 / 日志'
$pending1 = Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending'
$pending2 = Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired'
$pendingReboot = ($pending1 -or $pending2)
if ($pendingReboot) {
    Add-Result WARN '存在挂起的重启操作（CBS RebootPending / WU RebootRequired）：重启后运行 Invoke-OhMyClean4Win11.ps1 -PostReboot 完成收尾' 'reboot'
} else {
    Add-Result PASS '无挂起的重启操作' 'reboot'
}

$freeGB = $null
try {
    $drive = Get-PSDrive -Name 'C' -ErrorAction Stop
    $freeGB = [math]::Round($drive.Free / 1GB, 2)
    Add-Result INFO ("C 盘可用空间：{0} GB（已用 {1} GB）" -f $freeGB, [math]::Round($drive.Used / 1GB, 2)) 'disk'
} catch { }

$logDir = Join-Path $env:LOCALAPPDATA 'OhMyClean4Win11\Logs'
if (Test-Path -LiteralPath $logDir) {
    $last = Get-ChildItem -LiteralPath $logDir -Filter '*.log' -ErrorAction SilentlyContinue | Sort-Object LastWriteTime -Descending | Select-Object -First 1
    if ($last) { Add-Result INFO ("最近日志：{0}" -f $last.FullName) 'log' }
} else {
    Add-Result INFO '尚未发现 OhMyClean4Win11 运行日志（可能还没执行过脚本）' 'log'
}

if ($Json) {
    $payload = [pscustomobject]@{
        summary = [pscustomobject]@{
            pass = $script:Pass
            fail = $script:Fail
            warn = $script:Warn
            info = $script:Info
        }
        build = $build
        isAdmin = $isAdmin
        hasThirdPartyAV = ($thirdPartyAV.Count -gt 0)
        thirdPartyAV = $thirdPartyAV
        pendingReboot = $pendingReboot
        freeSpaceGB = $freeGB
        results = $script:Items
    }
    $payload | ConvertTo-Json -Depth 5
} else {
    Write-Host ''
    Write-Host ("汇总：PASS={0} FAIL={1} WARN={2} INFO={3}" -f $script:Pass, $script:Fail, $script:Warn, $script:Info) -ForegroundColor Cyan
}
if ($script:Fail -gt 0) { exit 1 }
exit 0
