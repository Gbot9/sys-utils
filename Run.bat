@echo off
setlocal
cd /d "%~dp0"

rem Prefer the absolute path: PATH lookup can be unreliable in restricted shells.
set "PS=%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe"
if not exist "%PS%" set "PS=powershell"

rem -Sta is required for the WPF window
"%PS%" -Sta -NoProfile -ExecutionPolicy Bypass -File "%~dp0DistroKit.ps1"

if errorlevel 1 pause
endlocal
