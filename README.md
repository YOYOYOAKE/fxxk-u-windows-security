# fxxk-u-windows-security

Reversible PowerShell 7 scripts to turn off Windows 11's nagging security layers when you already use your own AV / firewall and know what you're doing.

Inspired by `fxxk-u-nvidia` — no file deletions, no ACL hacking, just standard Group Policy / Registry settings and clean rollback.

> **Warning**
> Disabling Microsoft Defender, SmartScreen, and Attachment Manager warnings removes built-in OS protections. Use this only if you understand the risks (ideally with a trusted third-party security tool installed).

## What It Changes

### `disable-win-security.ps1`
1. **SmartScreen** (System / Explorer / AppHost / Edge)
   - `EnableSmartScreen = 0`, `ShellSmartScreenLevel = Off`, `SmartScreenEnabled = Off`, `EnableWebContentEvaluation = 0`, Edge SmartScreen & PhishingFilter off.
2. **Microsoft Defender Policies** (prevents updates/reboots from re-enabling it)
   - `DisableAntiSpyware`, `DisableAntiVirus`, `AllowFastServiceStartup = 0`, `ServiceKeepAlive = 0`, `PUAProtection = 0`.
   - Real-Time Protection, Spynet / sample submission, MpEngine PUA, Scan, Reporting, Signature Updates policies disabled.
   - Syncs `Set-MpPreference` if Defender service is active and Tamper Protection is off.
3. **Windows Security Center UI**
   - Disables Security Center notifications & enhanced notifications, hides systray icon (`HideSystray = 1`).
   - Removes `HKLM\...\Run\SecurityHealth` autostart and stops `SecurityHealthSystray`.
4. **Services (best-effort, non-destructive)**
   - Disables `WinDefend`, `WdNisSvc`, `Sense`, `webthreatdefsvc`, and `webthreatdefusersvc*`.
   - Skips PPL-protected services (`SecurityHealthService`, `wscsvc`) cleanly without breaking system permissions.
5. **Attachment Manager / Internet Zone `1806` (MOTW popup)**
   - Sets `Internet Settings\Zones\{1,2,3}\1806 = 0` to stop the *"Your Internet security settings blocked one or more files from being opened"* dialog.
   - Sets `Policies\Attachments` (`SaveZoneInformation = 1`, `ScanWithAntiVirus = 1`).
   - Sets `Policies\Associations\LowRiskFileTypes`.
6. Runs `gpupdate /force`.

### `restore-win-security.ps1`
Reverts all registry keys, policy values, autostart entry, and service startup types back to Windows defaults, then runs `gpupdate /force`.

## Requirements
- Windows 11 (works best on Pro / Enterprise with Group Policy support)
- **PowerShell 7 (`pwsh`)** with Administrator privileges (or Windows 11 built-in `sudo`)
- If Defender **Tamper Protection** is still on, turn it off manually first in *Windows Security → Virus & threat protection → Manage settings*.

## Usage

Run with Windows 11 `sudo` (or an elevated `pwsh` prompt):

```powershell
# Disable
sudo pwsh -NoProfile -ExecutionPolicy Bypass -File .\disable-win-security.ps1

# Restore defaults
sudo pwsh -NoProfile -ExecutionPolicy Bypass -File .\restore-win-security.ps1
```

Reboot once afterwards so all policy and service changes fully take effect.

## Notes
- **Protected services warning**: Seeing `[WARN]` for `SecurityHealthService` or `wscsvc` is expected on Windows 11 — notifications, tray icon, and autostart are already turned off.
- **"Restore Internet security settings" toast**: After setting Internet Zone `1806 = 0`, Windows *Security and Maintenance* may display a red-X reminder claiming Internet security settings are not at the recommended level. **Do not click it** (it reverts `1806` back to prompt). You can mute it in *Control Panel → Security and Maintenance → Change Security and Maintenance settings*.
