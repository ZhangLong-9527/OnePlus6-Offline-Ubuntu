@echo off
setlocal
chcp 65001 >nul
"%~dp0tools\powershell\pwsh.exe" -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0Repair-Startup.ps1"
set "op6_exit=%ERRORLEVEL%"
pause
exit /b %op6_exit%
