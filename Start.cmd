@echo off
where pwsh.exe >nul 2>nul
if errorlevel 1 (
    powershell.exe -NoProfile -STA -File "%~dp0Gnilusha.ps1"
) else (
    pwsh.exe -NoProfile -STA -File "%~dp0Gnilusha.ps1"
)
if errorlevel 1 pause
