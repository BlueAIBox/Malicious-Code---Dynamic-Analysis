[CmdletBinding()]
param(
    [string]$Vmrun = "C:\Program Files (x86)\VMware\VMware Workstation\vmrun.exe",
    [string]$Vmx = "C:\Users\20706\Documents\Virtual Machines\Windows XP Professional (2)\Windows XP Professional (2).vmx",
    [string]$GuestUser = "Administrator",
    [string]$GuestPass = "123456",
    [Parameter(Mandatory=$true)]
    [string]$Snapshot,
    [string]$SampleExeName = "Lab11-03.exe",
    [string]$SampleDllName = "Lab11-03.dll",
    [string]$HostSampleDir = "",
    [int]$RunSeconds = 90,
    [string]$HostOut = "C:\Users\20706\Desktop\malware_pipeline\xp_dynamic\Lab11-03",
    [switch]$NoInitialRestore,
    [switch]$NoFinalRestore,
    [int]$ToolTimeoutSeconds = 180,
    [switch]$LaunchGuiTools
)

$ErrorActionPreference = "Stop"

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$HostHarness = Join-Path $ScriptDir "xp_run_dynamic.bat"
$GuestHarness = "C:\lab\harness\run_dynamic.bat"
$GuestSampleDir = "C:\lab\samples"
$GuestSampleExe = Join-Path $GuestSampleDir $SampleExeName
$GuestSampleDll = Join-Path $GuestSampleDir $SampleDllName
$GuestOut = "C:\lab\out\latest"

function Invoke-Vmrun {
    param([Parameter(ValueFromRemainingArguments=$true)] [string[]] $Args)
    & $Vmrun -T ws @Args
    if ($LASTEXITCODE -ne 0) {
        throw "vmrun failed: $($Args -join ' ')"
    }
}

function Try-Vmrun {
    param([Parameter(ValueFromRemainingArguments=$true)] [string[]] $Args)
    & $Vmrun -T ws @Args | Out-Null
    return $LASTEXITCODE
}

function Wait-GuestControl {
    param([int]$TimeoutSeconds = 180)
    $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
    while ((Get-Date) -lt $deadline) {
        & $Vmrun -T ws -gu $GuestUser -gp $GuestPass listProcessesInGuest $Vmx | Out-Null
        if ($LASTEXITCODE -eq 0) { return }
        Start-Sleep -Seconds 5
    }
    throw "Timed out waiting for VMware Tools guest command channel."
}

function Copy-GuestArtifact {
    param([string]$Name)
    $guestFile = "$GuestOut\$Name"
    $hostFile = Join-Path $HostOut $Name
    & $Vmrun -T ws -gu $GuestUser -gp $GuestPass copyFileFromGuestToHost $Vmx $guestFile $hostFile
    if ($LASTEXITCODE -eq 0) {
        Write-Host "[+] copied $Name"
    } else {
        Write-Host "[!] missing $Name"
    }
}

function Poll-DoneFile {
    param([int]$TimeoutSeconds)
    $doneHost = Join-Path $HostOut "done.txt"
    $statusHost = Join-Path $HostOut "status.txt"
    $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
    while ((Get-Date) -lt $deadline) {
        & $Vmrun -T ws -gu $GuestUser -gp $GuestPass copyFileFromGuestToHost $Vmx "$GuestOut\status.txt" $statusHost | Out-Null
        & $Vmrun -T ws -gu $GuestUser -gp $GuestPass copyFileFromGuestToHost $Vmx "$GuestOut\done.txt" $doneHost | Out-Null
        if (Test-Path $doneHost) { return $true }
        Start-Sleep -Seconds 5
    }
    return $false
}

if (-not (Test-Path $Vmrun)) { throw "vmrun not found: $Vmrun" }
if (-not (Test-Path $HostHarness)) { throw "host harness not found: $HostHarness" }

New-Item -ItemType Directory -Force -Path $HostOut | Out-Null

try {
    if (-not $NoInitialRestore) {
        Write-Host "[1/9] Reverting XP snapshot: $Snapshot"
        Invoke-Vmrun revertToSnapshot $Vmx $Snapshot
    } else {
        Write-Host "[1/9] Initial snapshot restore skipped"
    }

    Write-Host "[2/9] Starting XP VM"
    & $Vmrun -T ws start $Vmx gui | Out-Null

    Write-Host "[3/9] Waiting for VMware Tools guest command channel"
    Wait-GuestControl -TimeoutSeconds $ToolTimeoutSeconds

    Write-Host "[4/9] Preparing guest directories"
    Invoke-Vmrun -gu $GuestUser -gp $GuestPass runProgramInGuest $Vmx "C:\WINDOWS\System32\cmd.exe" "/c if not exist C:\lab mkdir C:\lab"
    Invoke-Vmrun -gu $GuestUser -gp $GuestPass runProgramInGuest $Vmx "C:\WINDOWS\System32\cmd.exe" "/c if not exist C:\lab\harness mkdir C:\lab\harness"
    Invoke-Vmrun -gu $GuestUser -gp $GuestPass runProgramInGuest $Vmx "C:\WINDOWS\System32\cmd.exe" "/c if not exist C:\lab\samples mkdir C:\lab\samples"
    Invoke-Vmrun -gu $GuestUser -gp $GuestPass runProgramInGuest $Vmx "C:\WINDOWS\System32\cmd.exe" "/c if not exist C:\lab\out mkdir C:\lab\out"

    Write-Host "[5/9] Copying harness to XP"
    Invoke-Vmrun -gu $GuestUser -gp $GuestPass copyFileFromHostToGuest $Vmx $HostHarness $GuestHarness

    if ($HostSampleDir -and (Test-Path $HostSampleDir)) {
        $hostExe = Join-Path $HostSampleDir $SampleExeName
        $hostDll = Join-Path $HostSampleDir $SampleDllName
        if (Test-Path $hostExe) {
            Write-Host "[5/9] Copying sample EXE to XP"
            Invoke-Vmrun -gu $GuestUser -gp $GuestPass copyFileFromHostToGuest $Vmx $hostExe $GuestSampleExe
        }
        if (Test-Path $hostDll) {
            Write-Host "[5/9] Copying sample DLL to XP"
            Invoke-Vmrun -gu $GuestUser -gp $GuestPass copyFileFromHostToGuest $Vmx $hostDll $GuestSampleDll
        }
    }

    if ($LaunchGuiTools) {
        Write-Host "[6/9] Launching OllyDbg and Process Explorer for GUI evidence"
        & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $ScriptDir "Invoke-XpGuiTools.ps1") `
            -Vmrun $Vmrun -Vmx $Vmx -GuestUser $GuestUser -GuestPass $GuestPass -HostOut $HostOut -SamplePath $GuestSampleExe | Out-Host
    }

    Write-Host "[6/9] Starting XP dynamic harness"
    & $Vmrun -T ws -gu $GuestUser -gp $GuestPass runProgramInGuest $Vmx $GuestHarness $GuestSampleExe $RunSeconds
    if ($LASTEXITCODE -ne 0) {
        Write-Host "[!] harness returned $LASTEXITCODE; will still poll/copy artifacts"
    }

    Write-Host "[7/9] Checking completion marker"
    $pollSeconds = [Math]::Max($RunSeconds + 90, 180)
    $done = Poll-DoneFile -TimeoutSeconds $pollSeconds
    if (-not $done) {
        Write-Host "[!] done.txt was not observed before timeout; copying whatever exists"
    }

    Write-Host "[8/9] Copying dynamic artifacts to host"
    $files = @(
        "run_meta.txt", "status.txt", "done.txt",
        "tasklist_before.txt", "tasklist_after.txt",
        "tasklist_modules_before.txt", "tasklist_modules_after.txt",
        "netstat_before.txt", "netstat_after.txt",
        "services_before.txt", "services_after.txt",
        "reg_export_before.txt", "reg_export_after.txt",
        "hkcu_run_before.reg", "hkcu_run_after.reg",
        "hklm_run_before.reg", "hklm_run_after.reg",
        "services_before.reg", "services_after.reg",
        "system32_targets_before.txt", "system32_targets_after.txt",
        "cisvc_copy_before.txt", "cisvc_fc_diff.txt",
        "procmon.pml", "procmon.csv", "procmon_stop.txt", "procmon_export.txt"
    )
    foreach ($file in $files) { Copy-GuestArtifact $file }

}
finally {
    if (-not $NoFinalRestore) {
        Write-Host "[9/9] Restoring XP snapshot after collection: $Snapshot"
        & $Vmrun -T ws revertToSnapshot $Vmx $Snapshot | Out-Host
    } else {
        Write-Host "[9/9] Final snapshot restore skipped"
    }
}

Write-Host "[*] Dynamic collection finished."
Write-Host "[*] Logs saved to: $HostOut"
Get-ChildItem -LiteralPath $HostOut | Select-Object Name,Length,LastWriteTime | Format-Table -AutoSize
