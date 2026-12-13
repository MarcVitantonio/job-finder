@echo off
title Job Finder setup
if not exist "%~dp0install.ps1" (
  echo.
  echo   Please unzip Job-Finder-Setup first: right-click it, choose Extract All,
  echo   then open the new folder and double-click "Install Job Finder".
  echo.
  pause
  exit /b 1
)
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0install.ps1"
