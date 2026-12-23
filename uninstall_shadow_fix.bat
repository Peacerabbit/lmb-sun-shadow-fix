@echo off
title LarpMoreBetter v0.8.1 - Sun Shadow Fix Uninstaller
powershell -STA -NoProfile -ExecutionPolicy Bypass -File "%~dp0scripts\apply_fix.ps1" -Action uninstall
echo.
pause
