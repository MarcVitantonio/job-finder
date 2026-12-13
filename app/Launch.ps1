# Job Finder launcher
# Started by the Desktop and Start menu shortcuts. Before opening the app it checks GitHub for a
# newer version and installs it safely:
#   - every downloaded file must match the checksum in manifest.json, and the app must load
#     without errors, or nothing is changed;
#   - the current version is kept in "previous" and put back if copying fails;
#   - no internet, or a slow connection (5 seconds), just opens the current version.
# Run with -Install (from install.ps1, with JOBFINDER_SOURCE set to the unzipped Setup folder)
# to copy everything in and create the shortcuts and the Settings > Apps entry.
param([switch]$Install, [switch]$NoStart)

$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Add-Type -AssemblyName System.Windows.Forms

$Source    = if ($env:JOBFINDER_SOURCE) { $env:JOBFINDER_SOURCE } else { 'https://raw.githubusercontent.com/MarcVitantonio/job-finder/main' }
$AppDir    = $PSScriptRoot
$DataDir   = if ($env:JOBFINDER_DATA) { $env:JOBFINDER_DATA } else { Join-Path $env:APPDATA 'Job Finder' }
$TestMode  = [bool]$env:JOBFINDER_SHORTCUTS        # tests put shortcuts in a scratch folder and skip the registry
$LogFile   = Join-Path $DataDir 'update-log.txt'
New-Item -ItemType Directory -Force $DataDir | Out-Null

function Write-Log($m) { try { Add-Content -Path $LogFile -Value "$(Get-Date -Format s)  $m" -Encoding UTF8 } catch {} }

function Get-Bytes($url, $timeoutMs) {
  $req = [Net.WebRequest]::Create($url); $req.Timeout = $timeoutMs
  if ($req -is [Net.HttpWebRequest]) { $req.ReadWriteTimeout = $timeoutMs; $req.UserAgent = 'JobFinder-Updater'; $req.Headers['Cache-Control'] = 'no-cache' }
  $res = $req.GetResponse()
  try { $ms = New-Object IO.MemoryStream; $res.GetResponseStream().CopyTo($ms); , $ms.ToArray() } finally { $res.Close() }
}
function Get-Sha256($bytes) { $h = [Security.Cryptography.SHA256]::Create(); -join ($h.ComputeHash($bytes) | ForEach-Object { $_.ToString('x2') }) }
function Read-LocalManifest {
  $f = Join-Path $AppDir 'manifest.json'
  if (Test-Path $f) { try { Get-Content $f -Raw -Encoding UTF8 | ConvertFrom-Json } catch { $null } }
}
function Join-Url($base, $path) {
  if ($base -like 'http*') { $base + '/' + ((($path -split '/') | ForEach-Object { [Uri]::EscapeDataString($_) }) -join '/') } else { Join-Path $base $path }
}

# Returns the new manifest when an update was installed, $null when already up to date.
function Update-App($timeoutMs) {
  $bust = if ($Source -like 'http*') { "?t=$([DateTime]::UtcNow.Ticks)" } else { '' }
  $manifestBytes = Get-Bytes ((Join-Url $Source 'manifest.json') + $bust) $timeoutMs
  $remote = [Text.Encoding]::UTF8.GetString($manifestBytes).TrimStart([char]0xFEFF) | ConvertFrom-Json
  $local = Read-LocalManifest
  # (the installer always copies everything, which also repairs a damaged install)
  if (-not $Install -and $local -and [version]$local.version -ge [version]$remote.version) { return $null }

  $stage = Join-Path $env:TEMP ('JobFinder-update-' + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory $stage | Out-Null
  try {
    foreach ($f in $remote.files) {
      $v = if ($Source -like 'http*') { "?v=$($remote.version)" } else { '' }
      $b = Get-Bytes ((Join-Url $Source "app/$($f.name)") + $v) 30000
      if ((Get-Sha256 $b) -ne $f.sha256) { throw "download check failed for $($f.name)" }
      [IO.File]::WriteAllBytes((Join-Path $stage $f.name), $b)
    }
    foreach ($ps in Get-ChildItem $stage -Filter *.ps1) {
      $errs = $null; [void][Management.Automation.Language.Parser]::ParseFile($ps.FullName, [ref]$null, [ref]$errs)
      if ($errs.Count) { throw "$($ps.Name) in version $($remote.version) has errors" }
    }
    [IO.File]::WriteAllBytes((Join-Path $stage 'manifest.json'), $manifestBytes)

    # Keep the current version, then copy the new one in. Put the old one back if anything fails.
    $prev = Join-Path $AppDir 'previous'
    if ($local) {
      if (Test-Path $prev) { Remove-Item $prev -Recurse -Force }
      New-Item -ItemType Directory $prev | Out-Null
      Get-ChildItem $AppDir -File | Copy-Item -Destination $prev
    }
    try { Get-ChildItem $stage -File | Copy-Item -Destination $AppDir -Force }
    catch {
      if ($local) { Get-ChildItem $prev -File | Copy-Item -Destination $AppDir -Force }
      throw
    }
    Write-Log "updated $(if ($local) { $local.version } else { '(new install)' }) -> $($remote.version)"
    if (-not $TestMode) {
      $key = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\JobFinder'
      if (Test-Path $key) { Set-ItemProperty $key DisplayVersion $remote.version }
    }
    return $remote
  } finally { Remove-Item $stage -Recurse -Force -ErrorAction SilentlyContinue }
}

function New-Shortcut($path) {
  $ws = New-Object -ComObject WScript.Shell
  $s = $ws.CreateShortcut($path)
  $s.TargetPath = "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe"
  $s.Arguments = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -STA -File `"$AppDir\Launch.ps1`""
  $s.WorkingDirectory = $AppDir
  $s.IconLocation = "$AppDir\JobFinder.ico,0"
  $s.Description = 'Search Columbus-area job sites'
  $s.WindowStyle = 7
  $s.Save()
}

function Complete-Install {
  # Shortcuts on the Desktop and in the Start menu
  $desk  = if ($TestMode) { $env:JOBFINDER_SHORTCUTS } else { [Environment]::GetFolderPath('Desktop') }
  $start = if ($TestMode) { $env:JOBFINDER_SHORTCUTS } else { [Environment]::GetFolderPath('Programs') }
  New-Shortcut (Join-Path $desk 'Job Finder.lnk')
  New-Shortcut (Join-Path $start 'Job Finder.lnk')

  # Bring over keyword groups and job history from an older hand-copied folder, once
  if (-not (Test-Path (Join-Path $DataDir 'keywords.json'))) {
    $deskReal = [Environment]::GetFolderPath('Desktop')
    foreach ($old in @((Join-Path $deskReal 'Hospital Job Finder'), (Join-Path $deskReal 'Job Finder'))) {
      if (Test-Path (Join-Path $old 'keywords.json')) {
        foreach ($f in 'keywords.json', 'seen-jobs.txt') { if (Test-Path (Join-Path $old $f)) { Copy-Item (Join-Path $old $f) $DataDir } }
        Write-Log "kept settings from $old"; break
      }
    }
  }

  # Settings > Apps entry, so it can be removed like any other program
  if (-not $TestMode) {
    $key = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\JobFinder'
    New-Item -Path $key -Force | Out-Null
    $v = (Read-LocalManifest).version
    $props = @{
      DisplayName = 'Job Finder'; DisplayVersion = $v; Publisher = 'Job Finder'
      DisplayIcon = "$AppDir\JobFinder.ico"; InstallLocation = $AppDir; NoModify = 1; NoRepair = 1
      UninstallString = "`"$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe`" -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$AppDir\Uninstall.ps1`""
    }
    foreach ($k in $props.Keys) { Set-ItemProperty -Path $key -Name $k -Value $props[$k] }
  }
}

# ---------------------------------------------------------------- run
$updated = $null
try { $updated = Update-App $(if ($Install) { 30000 } else { 5000 }) }
catch {
  Write-Log "update skipped: $($_.Exception.Message)"
  if (-not (Read-LocalManifest)) {
    [void][System.Windows.Forms.MessageBox]::Show("Job Finder could not be downloaded. Check the internet connection and try again.`n`n$($_.Exception.Message)", 'Job Finder', 'OK', 'Warning')
    exit 1
  }
}

if ($Install) {
  Complete-Install
  if ($NoStart) { return }
  # Open the app in its own window so the installer can close. From now on updates come from GitHub.
  Remove-Item Env:JOBFINDER_SOURCE -ErrorAction SilentlyContinue
  Start-Process "$env:WINDIR\System32\WindowsPowerShell\v1.0\powershell.exe" -WindowStyle Hidden -ArgumentList @(
    '-NoProfile', '-ExecutionPolicy', 'Bypass', '-WindowStyle', 'Hidden', '-STA', '-File', "`"$AppDir\Launch.ps1`"")
  return
}
if ($NoStart) { return }

$env:JOBFINDER_DATA = $DataDir
if ($updated) { $env:JOBFINDER_UPDATED = $updated.version; $env:JOBFINDER_NOTE = [string]$updated.notes }
& (Join-Path $AppDir 'Job Finder.ps1')
