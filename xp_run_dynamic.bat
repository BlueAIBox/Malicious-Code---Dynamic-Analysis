@echo off
setlocal EnableExtensions

set SAMPLE=%~1
set RUN_SECONDS=%~2
if "%RUN_SECONDS%"=="" set RUN_SECONDS=90

set LAB=C:\lab
set TOOLS=%LAB%\tools
set OUT=%LAB%\out\latest
set PROCMON=%TOOLS%\Procmon\Procmon.exe

if "%SAMPLE%"=="" set SAMPLE=%LAB%\samples\Lab11-03.exe
for %%I in ("%SAMPLE%") do set SAMPLE_DIR=%%~dpI
for %%I in ("%SAMPLE%") do set SAMPLE_NAME=%%~nxI

if not exist "%LAB%" mkdir "%LAB%"
if not exist "%LAB%\out" mkdir "%LAB%\out"
if exist "%OUT%" rd /s /q "%OUT%"
mkdir "%OUT%"

echo [boot] > "%OUT%\status.txt"
echo sample=%SAMPLE% > "%OUT%\run_meta.txt"
echo run_seconds=%RUN_SECONDS% >> "%OUT%\run_meta.txt"
date /t >> "%OUT%\run_meta.txt"
time /t >> "%OUT%\run_meta.txt"

echo [baseline] >> "%OUT%\status.txt"
tasklist /v > "%OUT%\tasklist_before.txt" 2>&1
tasklist /m > "%OUT%\tasklist_modules_before.txt" 2>&1
netstat -ano > "%OUT%\netstat_before.txt" 2>&1
sc query CiSvc > "%OUT%\services_before.txt" 2>&1
reg export "HKCU\Software\Microsoft\Windows\CurrentVersion\Run" "%OUT%\hkcu_run_before.reg" > "%OUT%\reg_export_before.txt" 2>&1
reg export "HKLM\Software\Microsoft\Windows\CurrentVersion\Run" "%OUT%\hklm_run_before.reg" >> "%OUT%\reg_export_before.txt" 2>&1
reg export "HKLM\SYSTEM\CurrentControlSet\Services" "%OUT%\services_before.reg" >> "%OUT%\reg_export_before.txt" 2>&1
dir "C:\WINDOWS\System32\cisvc.exe" "C:\WINDOWS\System32\inet_epar32.dll" "C:\WINDOWS\System32\kernel64x.dll" > "%OUT%\system32_targets_before.txt" 2>&1
if exist "C:\WINDOWS\System32\cisvc.exe" copy /y "C:\WINDOWS\System32\cisvc.exe" "%OUT%\cisvc_before.exe" > "%OUT%\cisvc_copy_before.txt" 2>&1

echo [procmon start] >> "%OUT%\status.txt"
if exist "%PROCMON%" start "" "%PROCMON%" /AcceptEula /Quiet /Minimized /BackingFile "%OUT%\procmon.pml"
ping -n 4 127.0.0.1 > nul

echo [run sample] >> "%OUT%\status.txt"
if exist "%SAMPLE%" (
  pushd "%SAMPLE_DIR%"
  start "" "%SAMPLE_NAME%"
  popd
) else (
  echo sample_missing=%SAMPLE% >> "%OUT%\status.txt"
)

set /a WAIT_TIME=%RUN_SECONDS%+1
ping -n %WAIT_TIME% 127.0.0.1 > nul

echo [procmon stop] >> "%OUT%\status.txt"
if exist "%PROCMON%" "%PROCMON%" /Terminate /Quiet > "%OUT%\procmon_stop.txt" 2>&1
ping -n 6 127.0.0.1 > nul

echo [after] >> "%OUT%\status.txt"
tasklist /v > "%OUT%\tasklist_after.txt" 2>&1
tasklist /m > "%OUT%\tasklist_modules_after.txt" 2>&1
netstat -ano > "%OUT%\netstat_after.txt" 2>&1
sc query CiSvc > "%OUT%\services_after.txt" 2>&1
reg export "HKCU\Software\Microsoft\Windows\CurrentVersion\Run" "%OUT%\hkcu_run_after.reg" > "%OUT%\reg_export_after.txt" 2>&1
reg export "HKLM\Software\Microsoft\Windows\CurrentVersion\Run" "%OUT%\hklm_run_after.reg" >> "%OUT%\reg_export_after.txt" 2>&1
reg export "HKLM\SYSTEM\CurrentControlSet\Services" "%OUT%\services_after.reg" >> "%OUT%\reg_export_after.txt" 2>&1
dir "C:\WINDOWS\System32\cisvc.exe" "C:\WINDOWS\System32\inet_epar32.dll" "C:\WINDOWS\System32\kernel64x.dll" > "%OUT%\system32_targets_after.txt" 2>&1
if exist "%OUT%\cisvc_before.exe" fc /b "%OUT%\cisvc_before.exe" "C:\WINDOWS\System32\cisvc.exe" > "%OUT%\cisvc_fc_diff.txt" 2>&1

echo [procmon export] >> "%OUT%\status.txt"
if exist "%PROCMON%" if exist "%OUT%\procmon.pml" "%PROCMON%" /OpenLog "%OUT%\procmon.pml" /SaveAs "%OUT%\procmon.csv" > "%OUT%\procmon_export.txt" 2>&1

echo [done] >> "%OUT%\status.txt"
echo done > "%OUT%\done.txt"

endlocal
exit /b 0
