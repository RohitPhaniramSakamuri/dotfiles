# Decrypts C:, stops Windows re-encrypting it, and turns off Fast Startup.
# Refuses to run unless 01-backup.ps1 output is present.
# Usage (admin PowerShell):  .\02-bitlocker-off.ps1 -Backup E:\legion-backup
param([Parameter(Mandatory)][string]$Backup)
$ErrorActionPreference = 'Stop'

$me = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
if (-not $me.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { Write-Host 'Run this from an ADMIN PowerShell.' -ForegroundColor Red; exit 1 }

$v = Get-BitLockerVolume -MountPoint $env:SystemDrive
Write-Host "Current: $($v.VolumeStatus), protection $($v.ProtectionStatus), $($v.EncryptionPercentage)% encrypted"

if (-not (Test-Path "$Backup\SECRETS-keys.txt") -or -not (Test-Path "$Backup\SECRETS-bitlocker.txt")) { Write-Host 'Backup not found. Run 01-backup.ps1 first.' -ForegroundColor Red; exit 1 }
$saved = Get-Content "$Backup\SECRETS-bitlocker.txt" -Raw
foreach ($p in @($v.KeyProtector | Where-Object { $_.RecoveryPassword })) {
    if (-not $saved.Contains($p.RecoveryPassword)) { Write-Host 'The backup lacks the current recovery key. Re-run 01-backup.ps1.' -ForegroundColor Red; exit 1 }
}

# Stop automatic device encryption from coming back
Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\BitLocker' -Name PreventDeviceEncryption -Value 1 -Type DWord
# Fast Startup leaves NTFS half-mounted, which is unsafe when dual-booting
Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power' -Name HiberbootEnabled -Value 0 -Type DWord

if ($v.VolumeStatus -eq 'FullyDecrypted') { Write-Host 'C: is already fully decrypted.' -ForegroundColor Green; exit 0 }
if ($v.VolumeStatus -ne 'DecryptionInProgress') { Disable-BitLocker -MountPoint $env:SystemDrive | Out-Null }
Write-Host 'Decrypting in the background. Stay on AC power. Check progress with:  manage-bde -status C:'
Write-Host 'Do NOT partition until it says: Fully Decrypted / 0.0%' -ForegroundColor Yellow
