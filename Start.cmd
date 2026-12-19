@echo off
setlocal
chcp 65001 >nul
title OnePlus 6 Ubuntu Installer
"%~dp0tools\powershell\pwsh.exe" -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0Install.ps1" %*
set "op6_exit=%ERRORLEVEL%"
pause
exit /b %op6_exit%
