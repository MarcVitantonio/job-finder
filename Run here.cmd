@echo off
rem Runs the app from this folder (for trying changes before publishing)
start "" powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -STA -File "%~dp0app\Job Finder.ps1"
