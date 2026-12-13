@echo off
title Job Finder setup
powershell.exe -NoProfile -ExecutionPolicy Bypass -Command "[Net.ServicePointManager]::SecurityProtocol = 'Tls12'; iex ((New-Object Net.WebClient).DownloadString('https://raw.githubusercontent.com/MarcVitantonio/job-finder/main/install.ps1?t=%RANDOM%%RANDOM%'))"
