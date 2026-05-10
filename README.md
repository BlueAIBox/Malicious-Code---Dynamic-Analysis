# XP Dynamic Analysis Tool

This folder contains the host-side and XP-side dynamic analysis harness for the
Experiment 3 malware pipeline. The host never runs the sample. The host only
uses VMware `vmrun` to control the Windows XP guest.

## Files

- `Invoke-XpDynamicAnalysis.ps1`: host orchestrator. It restores the XP snapshot,
  starts the VM, copies the XP harness, runs the guest harness, pulls artifacts
  back to the host, then restores the snapshot again.
- `xp_run_dynamic.bat`: XP guest harness. It is copied to
  `C:\lab\harness\run_dynamic.bat`. It starts Procmon, runs the sample from
  `C:\lab\samples`, collects process/network/service/registry/file evidence, and
  exports Procmon PML/CSV.
- `Invoke-XpGuiTools.ps1`: optional GUI evidence tool. It launches OllyDbg and
  Process Explorer in XP, then saves a process list and screenshot.

## Important Implementation Note

On this XP + VMware Tools setup, invoking the BAT through
`cmd.exe /c C:\lab\harness\run_dynamic.bat ...` may return exit code 255 or fail
to create output files. The stable method is to run the BAT directly:

```powershell
vmrun -T ws -gu Administrator -gp 123456 runProgramInGuest <vmx> C:\lab\harness\run_dynamic.bat C:\lab\samples\Lab11-03.exe 90
```

`Invoke-XpDynamicAnalysis.ps1` now uses this direct BAT invocation method.

## Standard Run

Run on the host:

```powershell
cd C:\Users\20706\Downloads\work
powershell -NoProfile -ExecutionPolicy Bypass -File .\agent_tools\dynamic\Invoke-XpDynamicAnalysis.ps1 -Snapshot "<snapshot-name>" -RunSeconds 90
```

Run with OllyDbg and Process Explorer evidence:

```powershell
cd C:\Users\20706\Downloads\work
powershell -NoProfile -ExecutionPolicy Bypass -File .\agent_tools\dynamic\Invoke-XpDynamicAnalysis.ps1 -Snapshot "<snapshot-name>" -RunSeconds 90 -LaunchGuiTools
```

Only launch OllyDbg and Process Explorer:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\agent_tools\dynamic\Invoke-XpGuiTools.ps1
```

## Expected XP Layout

```text
C:\lab\samples\Lab11-03.exe
C:\lab\samples\Lab11-03.dll
C:\lab\tools\Procmon\Procmon.exe
C:\lab\tools\odbg110\OLLYDBG.EXE
C:\lab\tools\Process Explorer\<Process Explorer executable>
```

The harness starts the sample from `C:\lab\samples` so relative file access such
as `Lab11-03.dll` resolves correctly.

## Output

Default host output:

```text
C:\Users\20706\Desktop\malware_pipeline\xp_dynamic\Lab11-03
```

Important artifacts:

- `procmon.pml`
- `procmon.csv`
- `tasklist_before.txt` / `tasklist_after.txt`
- `tasklist_modules_before.txt` / `tasklist_modules_after.txt`
- `netstat_before.txt` / `netstat_after.txt`
- `services_before.txt` / `services_after.txt`
- `hkcu_run_before.reg` / `hkcu_run_after.reg`
- `hklm_run_before.reg` / `hklm_run_after.reg`
- `services_before.reg` / `services_after.reg`
- `system32_targets_before.txt` / `system32_targets_after.txt`
- `cisvc_fc_diff.txt`
- `gui_tools_processes.txt`
- `ollydbg_process_explorer_called.png`

