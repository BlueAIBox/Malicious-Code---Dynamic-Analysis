[CmdletBinding()]
param(
    [string]$Vmrun = "C:\Program Files (x86)\VMware\VMware Workstation\vmrun.exe",
    [string]$Vmx = "C:\Users\20706\Documents\Virtual Machines\Windows XP Professional (2)\Windows XP Professional (2).vmx",
    [string]$GuestUser = "Administrator",
    [string]$GuestPass = "123456",
    [string]$SamplePath = "C:\lab\samples\Lab11-03.exe",
    [string]$HostOut = "C:\Users\20706\Desktop\malware_pipeline\xp_dynamic\Lab11-03",
    [string]$OllyPath = "C:\lab\tools\odbg110\OLLYDBG.EXE",
    [switch]$NoScreenshot
)

$ErrorActionPreference = "Stop"
New-Item -ItemType Directory -Force -Path $HostOut | Out-Null

function Invoke-Vmrun {
    param([Parameter(ValueFromRemainingArguments=$true)] [string[]] $Args)
    & $Vmrun -T ws @Args
    if ($LASTEXITCODE -ne 0) {
        throw "vmrun failed: $($Args -join ' ')"
    }
}

function Try-LaunchGuest {
    param([string]$Program, [string]$Args = "")
    if ($Args) {
        & $Vmrun -T ws -gu $GuestUser -gp $GuestPass runProgramInGuest $Vmx -interactive -noWait $Program $Args
    } else {
        & $Vmrun -T ws -gu $GuestUser -gp $GuestPass runProgramInGuest $Vmx -interactive -noWait $Program
    }
    return $LASTEXITCODE
}

Write-Host "[GUI] Launching OllyDbg"
$ollyExit = Try-LaunchGuest -Program $OllyPath -Args $SamplePath
Write-Host "[GUI] OllyDbg launch exit code: $ollyExit"
Start-Sleep -Seconds 5

Write-Host "[GUI] Launching Process Explorer"
# Use cmd wildcard expansion so the Chinese executable name does not have to be embedded in this PowerShell file.
& $Vmrun -T ws -gu $GuestUser -gp $GuestPass runProgramInGuest $Vmx -interactive -noWait "C:\WINDOWS\System32\cmd.exe" "/c for %i in (\"C:\lab\tools\Process Explorer\*.exe\") do start \"\" \"%i\""
Write-Host "[GUI] Process Explorer wildcard launch exit code: $LASTEXITCODE"
Start-Sleep -Seconds 5

$procList = Join-Path $HostOut "gui_tools_processes.txt"
& $Vmrun -T ws -gu $GuestUser -gp $GuestPass listProcessesInGuest $Vmx | Out-File -FilePath $procList -Encoding UTF8

if (-not $NoScreenshot) {
    $shot = Join-Path $HostOut "ollydbg_process_explorer_called.png"
    & $Vmrun -T ws -gu $GuestUser -gp $GuestPass captureScreen $Vmx $shot
    if ($LASTEXITCODE -eq 0) {
        Write-Host "[GUI] screenshot saved: $shot"
    } else {
        Write-Host "[GUI] screenshot capture failed with code $LASTEXITCODE"
    }
}

Write-Host "[GUI] process list saved: $procList"
