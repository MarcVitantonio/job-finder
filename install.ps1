# Job Finder installer (run by "Install Job Finder.cmd", or paste this into Windows PowerShell:
#   irm https://raw.githubusercontent.com/MarcVitantonio/job-finder/main/install.ps1 | iex
# Puts the app in %LOCALAPPDATA%\Programs\Job Finder (no admin rights needed), adds Desktop and
# Start menu shortcuts, then opens it. Running it again repairs or updates an existing install.
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$Source = if ($env:JOBFINDER_SOURCE) { $env:JOBFINDER_SOURCE } else { 'https://raw.githubusercontent.com/MarcVitantonio/job-finder/main' }
$AppDir = if ($env:JOBFINDER_APPDIR) { $env:JOBFINDER_APPDIR } else { Join-Path $env:LOCALAPPDATA 'Programs\Job Finder' }

Write-Host ''
Write-Host '  Installing Job Finder...' -ForegroundColor Cyan
try {
  New-Item -ItemType Directory -Force $AppDir | Out-Null
  $launch = Join-Path $AppDir 'Launch.ps1'
  if ($Source -like 'http*') {
    (New-Object Net.WebClient).DownloadFile("$Source/app/Launch.ps1?t=$([DateTime]::UtcNow.Ticks)", $launch)
  } else {
    Copy-Item (Join-Path $Source 'app\Launch.ps1') $launch -Force
  }
  # Launch.ps1 downloads and checks every file, makes the shortcuts, then opens the app
  $p = Start-Process "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe" -Wait -PassThru -NoNewWindow -ArgumentList @(
    '-NoProfile', '-ExecutionPolicy', 'Bypass', '-STA', '-File', "`"$launch`"", '-Install')
  if ($p.ExitCode) { throw 'the download did not finish' }
  Write-Host '  Done. Job Finder is on the Desktop and in the Start menu.' -ForegroundColor Green
  Start-Sleep -Seconds 3
} catch {
  Write-Host "  Job Finder could not be installed: $($_.Exception.Message)" -ForegroundColor Red
  Write-Host '  Check the internet connection and try again.'
  Read-Host '  Press Enter to close'
}
