# Job Finder installer. Run "Install Job Finder.cmd" from the unzipped Job-Finder-Setup folder.
# Installs from the files in this folder (nothing is downloaded here), for the current user only:
#   program   %LOCALAPPDATA%\Programs\Job Finder
#   settings  %APPDATA%\Job Finder   (kept across updates and reinstalls)
# Adds Desktop and Start menu shortcuts and a Settings > Apps entry, then opens the app.
# Running it again repairs the install. Later updates come from GitHub when the app opens.
$ErrorActionPreference = 'Stop'
$Here   = $PSScriptRoot
$AppDir = if ($env:JOBFINDER_APPDIR) { $env:JOBFINDER_APPDIR } else { Join-Path $env:LOCALAPPDATA 'Programs\Job Finder' }

Write-Host ''
Write-Host '  Installing Job Finder...' -ForegroundColor Cyan
try {
  if (-not (Test-Path (Join-Path $Here 'manifest.json'))) { throw 'Unzip the download first, then run "Install Job Finder" from the unzipped folder.' }
  # Files from a download are marked "from the internet"; clear that so Windows does not ask about each one
  Get-ChildItem $Here -Recurse -File | Unblock-File
  New-Item -ItemType Directory -Force $AppDir | Out-Null
  Copy-Item (Join-Path $Here 'app\Launch.ps1') $AppDir -Force

  # Launch.ps1 checks every file against manifest.json, copies them, makes the shortcuts and opens the app
  $env:JOBFINDER_SOURCE = $Here
  & "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -STA -File (Join-Path $AppDir 'Launch.ps1') -Install
  if ($LASTEXITCODE) { throw 'the files could not be copied' }
  Write-Host '  Done. Job Finder is on the Desktop and in the Start menu.' -ForegroundColor Green
  Start-Sleep -Seconds 3
} catch {
  Write-Host "  Job Finder could not be installed: $($_.Exception.Message)" -ForegroundColor Red
  Read-Host '  Press Enter to close'
  exit 1
}
