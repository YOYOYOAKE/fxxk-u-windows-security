#Requires -Version 7.0
#Requires -RunAsAdministrator
<#
.SYNOPSIS
    回滚 disable-win-security.ps1 所做的所有修改，恢复 SmartScreen、Defender 策略与 Windows 安全中心默认状态。
#>

$ErrorActionPreference = 'Continue'

function Remove-RegValue {
    param(
        [Parameter(Mandatory)][string]$Path,
        [Parameter(Mandatory)][string]$Name
    )
    if (Test-Path $Path) {
        if (Get-ItemProperty -Path $Path -Name $Name -ErrorAction SilentlyContinue) {
            try {
                Remove-ItemProperty -Path $Path -Name $Name -Force -ErrorAction Stop
                Write-Host "[OK] 已删除 $Path -> $Name" -ForegroundColor Green
            } catch {
                Write-Host "[WARN] 无法删除 $Path -> $Name : $($_.Exception.Message)" -ForegroundColor Yellow
            }
        }
    }
}

Write-Host "`n=== 1. 恢复 SmartScreen ===" -ForegroundColor Cyan
Remove-RegValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' -Name 'EnableSmartScreen'
Remove-RegValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' -Name 'ShellSmartScreenLevel'
Remove-RegValue -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer' -Name 'SmartScreenEnabled'
Remove-RegValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' -Name 'SmartScreenEnabled'
Remove-RegValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' -Name 'SmartScreenPuaEnabled'
Remove-RegValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\MicrosoftEdge\PhishingFilter' -Name 'EnabledV9'

Remove-RegValue -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer' -Name 'SmartScreenEnabled'
Remove-RegValue -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\AppHost' -Name 'EnableWebContentEvaluation'
if (Test-Path 'HKCU:\Software\Microsoft\Edge\SmartScreenEnabled') {
    New-ItemProperty -Path 'HKCU:\Software\Microsoft\Edge\SmartScreenEnabled' -Name '(default)' -Value 1 -PropertyType DWord -Force | Out-Null
}
if (Test-Path 'HKCU:\Software\Microsoft\Edge\SmartScreenPuaEnabled') {
    New-ItemProperty -Path 'HKCU:\Software\Microsoft\Edge\SmartScreenPuaEnabled' -Name '(default)' -Value 1 -PropertyType DWord -Force | Out-Null
}

Write-Host "`n=== 2. 移除 Microsoft Defender 禁用策略 ===" -ForegroundColor Cyan
@(
    'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\Real-Time Protection',
    'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\Spynet',
    'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\MpEngine',
    'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\Reporting',
    'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\Signature Updates',
    'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\Scan',
    'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender Security Center\Notifications',
    'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender Security Center\Systray'
) | ForEach-Object {
    if (Test-Path $_) {
        try {
            Remove-Item -Path $_ -Recurse -Force -ErrorAction Stop
            Write-Host "[OK] 已移除策略键 $_" -ForegroundColor Green
        } catch {
            Write-Host "[WARN] 无法移除 $_ : $($_.Exception.Message)" -ForegroundColor Yellow
        }
    }
}

@('DisableAntiSpyware', 'DisableAntiVirus', 'AllowFastServiceStartup', 'ServiceKeepAlive', 'PUAProtection') | ForEach-Object {
    Remove-RegValue -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender' -Name $_
}

Write-Host "`n=== 3. 恢复 Windows 安全中心通知与自启 ===" -ForegroundColor Cyan
Remove-RegValue -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Notifications\Settings\Windows.Defender.SecurityCenter' -Name 'Enabled'
Remove-RegValue -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Notifications\Settings\Microsoft.Windows.SecHealthUI_cw5n1h2txyewy!SecHealthUI' -Name 'Enabled'

try {
    New-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Run' -Name 'SecurityHealth' -Value 'C:\WINDOWS\system32\SecurityHealthSystray.exe' -PropertyType String -Force | Out-Null
    Write-Host "[OK] 已恢复 SecurityHealth 自启" -ForegroundColor Green
} catch {
    Write-Host "[WARN] 无法恢复 SecurityHealth 自启: $($_.Exception.Message)" -ForegroundColor Yellow
}

Write-Host "`n=== 4. 恢复服务默认启动类型 ===" -ForegroundColor Cyan
$defaults = @{
    'SecurityHealthService' = 3
    'wscsvc'                = 2
    'webthreatdefsvc'       = 3
    'webthreatdefusersvc'   = 2
    'WinDefend'             = 3
    'WdNisSvc'              = 3
    'Sense'                 = 3
}
Get-Service -Name 'webthreatdefusersvc*' -ErrorAction SilentlyContinue | ForEach-Object {
    $defaults[$_.Name] = 2
}

foreach ($entry in $defaults.GetEnumerator()) {
    $regPath = "HKLM:\SYSTEM\CurrentControlSet\Services\$($entry.Key)"
    if (Test-Path $regPath) {
        try {
            New-ItemProperty -Path $regPath -Name 'Start' -Value $entry.Value -PropertyType DWord -Force -ErrorAction Stop | Out-Null
            Write-Host "[OK] 服务 $($entry.Key) 启动类型已恢复为 $($entry.Value)" -ForegroundColor Green
        } catch {
            Write-Host "[WARN] 无法恢复服务 $($entry.Key): $($_.Exception.Message)" -ForegroundColor Yellow
        }
    }
}

Write-Host "`n=== 5. 恢复附件管理器 / Internet 区域 1806 设置 ===" -ForegroundColor Cyan
foreach ($z in 1..3) {
    Remove-RegValue -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Internet Settings\Zones\$z" -Name '1806'
}
$zoneDefaults = @{ 1 = 0; 2 = 1; 3 = 1 }
foreach ($entry in $zoneDefaults.GetEnumerator()) {
    $zp = "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Internet Settings\Zones\$($entry.Key)"
    if (Test-Path $zp) {
        New-ItemProperty -Path $zp -Name '1806' -Value $entry.Value -PropertyType DWord -Force | Out-Null
        Write-Host "[OK] HKLM Zone $($entry.Key) -> 1806 恢复为 $($entry.Value)" -ForegroundColor Green
    }
}
Remove-RegValue -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\Attachments' -Name 'SaveZoneInformation'
Remove-RegValue -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\Attachments' -Name 'ScanWithAntiVirus'
Remove-RegValue -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Attachments' -Name 'SaveZoneInformation'
if (Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Attachments') {
    New-ItemProperty -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Attachments' -Name 'ScanWithAntiVirus' -Value 3 -PropertyType DWord -Force | Out-Null
}
Remove-RegValue -Path 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\Associations' -Name 'LowRiskFileTypes'
Remove-RegValue -Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Associations' -Name 'LowRiskFileTypes'

Write-Host "`n=== 6. 刷新组策略 ===" -ForegroundColor Cyan
gpupdate /force | Out-Null
Write-Host "[DONE] 已恢复默认配置，建议重启电脑生效。" -ForegroundColor Green
