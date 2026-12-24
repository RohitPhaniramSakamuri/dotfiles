# Saves licence keys, BitLocker recovery key, boot files, drivers and a hardware baseline.
# Does not change Windows settings. The output contains SECRETS: keep it offline.
# Usage (admin PowerShell):  .\01-backup.ps1 -Dest E:\legion-backup
# Small stick: add -SkipGpuDrivers (about 1 GB instead of 5; GPU drivers are downloadable)
param([Parameter(Mandatory)][string]$Dest, [switch]$SkipGpuDrivers)
$ErrorActionPreference = 'Stop'

$me = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
if (-not $me.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { Write-Host 'Run this from an ADMIN PowerShell.' -ForegroundColor Red; exit 1 }
if ($Dest -notmatch '^[A-Za-z]:\\') { Write-Host 'Dest must be a full path such as E:\legion-backup' -ForegroundColor Red; exit 1 }
$destDisk = (Get-Partition -DriveLetter $Dest.Substring(0,1)).DiskNumber
$winDisk  = (Get-Partition -DriveLetter $env:SystemDrive.Substring(0,1)).DiskNumber
if ($destDisk -eq $winDisk) { Write-Host 'Dest is on the internal SSD. Use a USB/external drive.' -ForegroundColor Red; exit 1 }
if (Test-Path "$Dest\SECRETS-keys.txt") { Write-Host 'A backup already exists there. Pick a new folder.' -ForegroundColor Red; exit 1 }

New-Item -ItemType Directory -Force "$Dest\drivers","$Dest\esp","$Dest\color-profiles","$Dest\baseline" | Out-Null
$results = [ordered]@{}
function Invoke-Step([string]$Name, [scriptblock]$Body) {
    try { & $Body; $script:results[$Name] = 'OK' } catch { $script:results[$Name] = "FAILED: $($_.Exception.Message)" }
}

# Slowest job runs alongside everything else
$drv = if (-not $SkipGpuDrivers) { Start-Process pnputil.exe -ArgumentList '/export-driver','*',"`"$Dest\drivers`"" -PassThru -WindowStyle Hidden }
if ($drv) { $null = $drv.Handle }

Invoke-Step 'Windows keys' {
    $s = Get-CimInstance SoftwareLicensingService
    if (-not $s.OA3xOriginalProductKey) { throw 'no firmware key returned' }
    $bk = (Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SoftwareProtectionPlatform').BackupProductKeyDefault
    @("Firmware (OEM, the one that matters): $($s.OA3xOriginalProductKey)",
      "Firmware key description: $($s.OA3xOriginalProductKeyDescription)",
      "Registry backup key: $bk",
      "Laptop serial number: $((Get-CimInstance Win32_BIOS).SerialNumber)",
      "Edition: Windows 11 Home (Core)") | Out-File "$Dest\SECRETS-keys.txt" -Encoding utf8
    cscript.exe //nologo "$env:windir\System32\slmgr.vbs" /dlv | Out-File "$Dest\SECRETS-licence-status.txt" -Encoding utf8
}
Invoke-Step 'BitLocker info' {
    manage-bde.exe -status | Out-File "$Dest\baseline\bitlocker-status.txt" -Encoding utf8
    $v = Get-BitLockerVolume -MountPoint $env:SystemDrive
    $rp = @($v.KeyProtector | Where-Object { $_.RecoveryPassword })
    $out = @("VolumeStatus: $($v.VolumeStatus)", "ProtectionStatus: $($v.ProtectionStatus)")
    foreach ($p in $rp) { $out += "Key ID: $($p.KeyProtectorId)"; $out += "Recovery password: $($p.RecoveryPassword)" }
    if (-not $rp) { $out += 'NO RECOVERY PASSWORD EXISTS ON THIS VOLUME' }
    $out | Out-File "$Dest\SECRETS-bitlocker.txt" -Encoding utf8
}
Invoke-Step 'Boot files (ESP + BCD)' {
    $l = [char[]](90..71) | Where-Object { -not (Test-Path "${_}:\") } | Select-Object -First 1
    mountvol.exe "${l}:" /S
    if ($LASTEXITCODE) { throw 'could not mount ESP' }
    try {
        robocopy.exe "${l}:\" "$Dest\esp" /E /R:1 /W:1 /XF BCD BCD.LOG* /XD 'System Volume Information' /NFL /NDL /NJH /NJS | Out-Null
        if ($LASTEXITCODE -ge 8) { throw "robocopy code $LASTEXITCODE" }
    } finally { mountvol.exe "${l}:" /D }
    bcdedit.exe /export "$Dest\BCD-backup" | Out-Null
    if ($LASTEXITCODE) { throw 'BCD export failed' }
    bcdedit.exe /enum all | Out-File "$Dest\baseline\bcdedit.txt" -Encoding utf8
}
Invoke-Step 'Display colour profiles' {
    Copy-Item "$env:windir\System32\spool\drivers\color\*" "$Dest\color-profiles" -Recurse -Force
}
Invoke-Step 'Disk layout, Secure Boot, WinRE' {
    @("SecureBoot: $(Confirm-SecureBootUEFI)") + (reagentc.exe /info) | Out-File "$Dest\baseline\secureboot-winre.txt" -Encoding utf8
    Get-Partition | Select-Object DiskNumber,PartitionNumber,DriveLetter,Type,Offset,Size,GptType,Guid | Format-List | Out-File "$Dest\baseline\partitions.txt" -Encoding utf8
}
Invoke-Step 'Hardware baseline' {
    Get-PnpDevice -PresentOnly | Sort-Object Class | Select-Object Class,FriendlyName,Status,InstanceId | Export-Csv "$Dest\baseline\devices.csv" -NoTypeInformation -Encoding UTF8
    if (Get-Command nvidia-smi -ErrorAction SilentlyContinue) { nvidia-smi -q | Out-File "$Dest\baseline\nvidia-smi.txt" -Encoding utf8 }
    powercfg.exe /batteryreport /output "$Dest\baseline\battery.html" | Out-Null
}
Invoke-Step 'Lenovo firmware state (read-only calls)' {
    $gz = Get-CimInstance -Namespace root\wmi -ClassName LENOVO_GAMEZONE_DATA
    $lines = foreach ($m in 'IsSupportGSync','GetGSyncStatus','IsSupportIGPUMode','GetIGPUModeStatus','IsSupportSmartFan','GetSmartFanMode','GetThermalMode','GetPowerChargeMode','IsSupportOD','GetODStatus','GetCPUTemp','GetGPUTemp') {
        try { "$m = $((Invoke-CimMethod -InputObject $gz -MethodName $m).Data)" } catch { "$m = error: $($_.Exception.Message)" }
    }
    $lines | Out-File "$Dest\baseline\lenovo-gamezone.txt" -Encoding utf8
    Get-CimInstance -Namespace root\wmi -ClassName LENOVO_FAN_TABLE_DATA | Format-List * | Out-File "$Dest\baseline\lenovo-fan-tables.txt" -Encoding utf8
}
Invoke-Step 'Migration guide copy' { Copy-Item "$PSScriptRoot\MAP.md","$PSScriptRoot\hwcheck.sh" $Dest }

Write-Host 'Waiting for driver export...'
$code = 0
if ($drv) { $drv.WaitForExit(); $code = $drv.ExitCode }
else {
    $pub = $null
    foreach ($line in (pnputil.exe /enum-drivers)) {
        if ($line -match '^\s*Published Name:\s*(\S+)') { $pub = $Matches[1] }
        elseif ($line -match '^\s*Original Name:\s*(\S+)' -and $pub) {
            if ($Matches[1] -notmatch '^(nvlt|u0\d+|amdocl|amdvlk)\.inf$') {
                New-Item -ItemType Directory -Force "$Dest\drivers\$pub" | Out-Null
                pnputil.exe /export-driver $pub "$Dest\drivers\$pub" | Out-Null
                if ($LASTEXITCODE) { $code = $LASTEXITCODE }
            }
            $pub = $null
        }
    }
}
$infs = @(Get-ChildItem "$Dest\drivers" -Recurse -Filter *.inf).Count
$results['Driver export'] = if ($code -eq 0 -and $infs) { "OK ($infs driver packages)" } else { "FAILED: exit $code, $infs packages" }

$results.GetEnumerator() | ForEach-Object { Write-Host ("{0,-42} {1}" -f $_.Key, $_.Value) -ForegroundColor $(if ($_.Value -like 'OK*') {'Green'} else {'Red'}) }
if ($results.Values -like 'FAILED*') { Write-Host 'Do not continue until the red lines are resolved.' -ForegroundColor Red; exit 1 }
Write-Host "`nDone. Open SECRETS-keys.txt and SECRETS-bitlocker.txt and copy both to a password manager too."
