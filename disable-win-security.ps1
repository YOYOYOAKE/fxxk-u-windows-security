#Requires -Version 7.0
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    通过 Windows 标准组策略/注册表策略项关闭 SmartScreen、Microsoft Defender 及 Windows 安全中心通知/托盘/自启。
    可随时运行同目录下的 restore-win-security.ps1 回滚。
#>

$ErrorActionPreference = 'Continue'

function Set-RegValue {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string]$Name,
        [Parameter(Mandatory)]$Value,
        [string]$Type = 'DWord'
    )
    try {
        if (-not (Test-Path $Path)) {
            New-Item -Path $Path -Force | Out-Null
        }
        New-ItemProperty -Path $Path -Name $Name -Value $Value -PropertyType $Type -Force | Out-Null
        Write-Host "[OK] $Path -> $Name = $Value" -ForegroundColor Green
    } catch {
        Write-Host "[WARN] 无法写入 $Path -> $Name : $($_.Exception.Message)" -ForegroundColor Yellow
    }
}

Write-Host "`n=== 1. 关闭 SmartScreen（系统 / 应用 / Edge） ===" -ForegroundColor Cyan
# HKLM
Set-RegValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' -Name 'EnableSmartScreen' -Value 0 -Type 'DWord'
Set-RegValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' -Name 'ShellSmartScreenLevel' -Value 'Off' -Type 'String'
Set-RegValue -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer' -Name 'SmartScreenEnabled' -Value 'Off' -Type 'String'
Set-RegValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' -Name 'SmartScreenEnabled' -Value 0 -Type 'DWord'
Set-RegValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' -Name 'SmartScreenPuaEnabled' -Value 0 -Type 'DWord'
Set-RegValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\MicrosoftEdge\PhishingFilter' -Name 'EnabledV9' -Value 0 -Type 'DWord'

# HKCU（保证幂等）
Set-RegValue -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer' -Name 'SmartScreenEnabled' -Value 'Off' -Type 'String'
Set-RegValue -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\AppHost' -Name 'EnableWebContentEvaluation' -Value 0 -Type 'DWord'
Set-RegValue -Path 'HKCU:\Software\Microsoft\Edge\SmartScreenEnabled' -Name '(default)' -Value 0 -Type 'DWord'
Set-RegValue -Path 'HKCU:\Software\Microsoft\Edge\SmartScreenPuaEnabled' -Name '(default)' -Value 0 -Type 'DWord'

Write-Host "`n=== 2. 写入 Microsoft Defender 禁用策略（防止更新或重启后重新拉起） ===" -ForegroundColor Cyan
Set-RegValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender' -Name 'DisableAntiSpyware' -Value 1 -Type 'DWord'
Set-RegValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender' -Name 'DisableAntiVirus' -Value 1 -Type 'DWord'
Set-RegValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender' -Name 'AllowFastServiceStartup' -Value 0 -Type 'DWord'
Set-RegValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender' -Name 'ServiceKeepAlive' -Value 0 -Type 'DWord'
Set-RegValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender' -Name 'PUAProtection' -Value 0 -Type 'DWord'

Set-RegValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection' -Name 'DisableRealtimeMonitoring' -Value 1 -Type 'DWord'
Set-RegValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection' -Name 'DisableBehaviorMonitoring' -Value 1 -Type 'DWord'
Set-RegValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection' -Name 'DisableOnAccessProtection' -Value 1 -Type 'DWord'
Set-RegValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection' -Name 'DisableScanOnRealtimeEnable' -Value 1 -Type 'DWord'
Set-RegValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection' -Name 'DisableIOAVProtection' -Value 1 -Type 'DWord'

Set-RegValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\Spynet' -Name 'SpynetReporting' -Value 0 -Type 'DWord'
Set-RegValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\Spynet' -Name 'SubmitSamplesConsent' -Value 2 -Type 'DWord'

Set-RegValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\MpEngine' -Name 'MpEnablePus' -Value 0 -Type 'DWord'
Set-RegValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\Reporting' -Name 'DisableEnhancedNotifications' -Value 1 -Type 'DWord'
Set-RegValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\Signature Updates' -Name 'ForceUpdateFromMU' -Value 0 -Type 'DWord'

Set-RegValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\Scan' -Name 'DisableArchiveScanning' -Value 1 -Type 'DWord'
Set-RegValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\Scan' -Name 'DisableEmailScanning' -Value 1 -Type 'DWord'
Set-RegValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\Scan' -Name 'DisableRemovableDriveScanning' -Value 1 -Type 'DWord'
Set-RegValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\Scan' -Name 'DisableScanningNetworkFiles' -Value 1 -Type 'DWord'

# 若 Defender 服务仍在响应，同步下发偏好设置
try {
    $status = Get-MpComputerStatus -ErrorAction Stop
    if ($status.AMServiceEnabled -and -not $status.IsTamperProtected) {
        Set-MpPreference -DisableRealtimeMonitoring $true `
                         -DisableBehaviorMonitoring $true `
                         -DisableIOAVProtection $true `
                         -DisableScriptScanning $true `
                         -PUAProtection Disabled `
                         -MAPSReporting Disabled `
                         -SubmitSamplesConsent NeverSend -ErrorAction Stop
        Write-Host "[OK] 已同步 Set-MpPreference" -ForegroundColor Green
    } elseif ($status.IsTamperProtected) {
        Write-Host "[WARN] 检测到篡改保护开启！请先到「Windows 安全中心 -> 病毒和威胁防护 -> 管理设置」手动关闭篡改保护后重跑本脚本。" -ForegroundColor Yellow
    } else {
        Write-Host "[INFO] Defender 核心服务未运行，跳过 Set-MpPreference" -ForegroundColor Gray
    }
} catch {
    Write-Host "[INFO] 跳过 Set-MpPreference: $($_.Exception.Message)" -ForegroundColor Gray
}

Write-Host "`n=== 3. 关闭 Windows 安全中心通知、托盘图标与开机自启 ===" -ForegroundColor Cyan
Set-RegValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender Security Center\Notifications' -Name 'DisableNotifications' -Value 1 -Type 'DWord'
Set-RegValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender Security Center\Notifications' -Name 'DisableEnhancedNotifications' -Value 1 -Type 'DWord'
Set-RegValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender Security Center\Systray' -Name 'HideSystray' -Value 1 -Type 'DWord'

Set-RegValue -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Notifications\Settings\Windows.Defender.SecurityCenter' -Name 'Enabled' -Value 0 -Type 'DWord'
Set-RegValue -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Notifications\Settings\Microsoft.Windows.SecHealthUI_cw5n1h2txyewy!SecHealthUI' -Name 'Enabled' -Value 0 -Type 'DWord'

# 移除 SecurityHealthSystray 自启
try {
    $runPath = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run'
    if (Get-ItemProperty -Path $runPath -Name 'SecurityHealth' -ErrorAction SilentlyContinue) {
        Remove-ItemProperty -Path $runPath -Name 'SecurityHealth' -Force -ErrorAction Stop
        Write-Host "[OK] 已移除 HKLM Run -> SecurityHealth 自启" -ForegroundColor Green
    } else {
        Write-Host "[INFO] SecurityHealth 自启项已不存在" -ForegroundColor Gray
    }
} catch {
    Write-Host "[WARN] 无法移除 SecurityHealth 自启: $($_.Exception.Message)" -ForegroundColor Yellow
}

# 结束托盘进程
Get-Process -Name 'SecurityHealthSystray' -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue

Write-Host "`n=== 4. 尝试通过常规方式禁用相关服务（受系统保护的服务会被跳过） ===" -ForegroundColor Cyan
$targetServices = @('SecurityHealthService', 'wscsvc', 'webthreatdefsvc', 'WinDefend', 'WdNisSvc', 'Sense')
$perUserServices = Get-Service -Name 'webthreatdefusersvc*' -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name
$allTargets = @($targetServices + 'webthreatdefusersvc' + $perUserServices) | Select-Object -Unique

foreach ($svcName in $allTargets) {
    $regPath = "HKLM:\SYSTEM\CurrentControlSet\Services\$svcName"
    if (-not (Test-Path $regPath)) { continue }

    try {
        New-ItemProperty -Path $regPath -Name 'Start' -Value 4 -PropertyType DWord -Force -ErrorAction Stop | Out-Null
        Write-Host "[OK] 服务 $svcName 启动类型已设为 Disabled (4)" -ForegroundColor Green
    } catch {
        Write-Host "[WARN] 服务 $svcName 受系统保护，无法修改启动类型（属 Windows 正常限制，不强制破坏权限）: $($_.Exception.Message)" -ForegroundColor Yellow
    }

    try {
        $svc = Get-Service -Name $svcName -ErrorAction SilentlyContinue
        if ($svc -and $svc.Status -eq 'Running') {
            Stop-Service -Name $svcName -Force -ErrorAction Stop
            Write-Host "[OK] 已停止服务 $svcName" -ForegroundColor Green
        }
    } catch {
        Write-Host "[INFO] 无法立即停止运行中的 $svcName（重启后生效或受系统保护）: $($_.Exception.Message)" -ForegroundColor Gray
    }
}

Write-Host "`n=== 5. 关闭附件管理器 / Internet 区域 1806 安全警告（MOTW 弹窗） ===" -ForegroundColor Cyan
# Zones 1 (Intranet), 2 (Trusted), 3 (Internet): 1806 = 0 (允许启动应用和不安全文件，不提示)
foreach ($hive in @('HKCU', 'HKLM')) {
    foreach ($z in 1..3) {
        Set-RegValue -Path "${hive}:\Software\Microsoft\Windows\CurrentVersion\Internet Settings\Zones\$z" -Name '1806' -Value 0 -Type 'DWord'
    }
    Set-RegValue -Path "${hive}:\Software\Microsoft\Windows\CurrentVersion\Policies\Attachments" -Name 'SaveZoneInformation' -Value 1 -Type 'DWord'
    Set-RegValue -Path "${hive}:\Software\Microsoft\Windows\CurrentVersion\Policies\Attachments" -Name 'ScanWithAntiVirus' -Value 1 -Type 'DWord'
}

$lowRisk = '.exe;.bat;.cmd;.msi;.msp;.ps1;.vbs;.js;.reg;.zip;.7z;.rar;.scr;.com;.lnk;.url;.dll;.htm;.html'
Set-RegValue -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\Associations' -Name 'LowRiskFileTypes' -Value $lowRisk -Type 'String'
Set-RegValue -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Associations' -Name 'LowRiskFileTypes' -Value $lowRisk -Type 'String'

Write-Host "`n=== 6. 刷新组策略 ===" -ForegroundColor Cyan
gpupdate /force | Out-Null
Write-Host "[DONE] 配置完成。建议重启一次电脑使所有策略和服务状态完全生效。" -ForegroundColor Green
