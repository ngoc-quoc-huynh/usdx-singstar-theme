@echo off
title SingStar Theme Installer

if exist "%~dp0scripts\install.ps1" "%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\install.ps1"
if not exist "%~dp0scripts\install.ps1" echo Files are missing. Extract the whole ZIP first, then run install.bat again.

echo.
pause
