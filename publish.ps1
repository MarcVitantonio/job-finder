# Publishes the files in .\app as a new version. Every installed copy picks it up the next
# time Job Finder is opened.
#
#   .\publish.ps1                      next version (1.0.3 -> 1.0.4)
#   .\publish.ps1 -Note "Faster search" short note shown in his footer after updating
#   .\publish.ps1 -Version 1.1.0       choose the version yourself
#
# Checks first: every .ps1 must load without errors, and the version must go up.
param([string]$Version, [string]$Note = '')
$ErrorActionPreference = 'Stop'
Set-Location $PSScriptRoot

$files = 'Job Finder.ps1', 'Launch.ps1', 'Uninstall.ps1', 'READ ME.txt', 'JobFinder.ico'
foreach ($f in $files) { if (-not (Test-Path "app\$f")) { throw "app\$f is missing" } }
foreach ($f in $files | Where-Object { $_ -like '*.ps1' }) {
  $errs = $null; [void][Management.Automation.Language.Parser]::ParseFile((Resolve-Path "app\$f"), [ref]$null, [ref]$errs)
  if ($errs.Count) { throw "app\$f has errors: $($errs[0].Message) (line $($errs[0].Extent.StartLineNumber))" }
}

$old = if (Test-Path manifest.json) { [version](Get-Content manifest.json -Raw | ConvertFrom-Json).version } else { [version]'0.0.0' }
if (-not $Version) { $Version = "$($old.Major).$($old.Minor).$($old.Build + 1)" }
if ([version]$Version -le $old) { throw "Version $Version must be higher than $old" }

$sha = [Security.Cryptography.SHA256]::Create()
$manifest = [ordered]@{
  version   = $Version
  published = (Get-Date -Format 'yyyy-MM-dd')
  notes     = $Note
  files     = @($files | ForEach-Object {
    [ordered]@{ name = $_; sha256 = (-join ($sha.ComputeHash([IO.File]::ReadAllBytes((Resolve-Path "app\$_"))) | ForEach-Object { $_.ToString('x2') })) } })
}
[IO.File]::WriteAllText((Join-Path $PSScriptRoot 'manifest.json'), ($manifest | ConvertTo-Json -Depth 4), (New-Object Text.UTF8Encoding($false)))

# Setup zip for new installs: the installer, manifest and app files
$stage = Join-Path $env:TEMP "JobFinder-setup-$Version"
$zip   = Join-Path $env:TEMP 'Job-Finder-Setup.zip'
Remove-Item $stage, $zip -Recurse -Force -ErrorAction SilentlyContinue
New-Item -ItemType Directory "$stage\Job Finder Setup\app" | Out-Null
foreach ($f in $files) { Copy-Item "app\$f" "$stage\Job Finder Setup\app\" }
Copy-Item 'install.ps1', 'Install Job Finder.cmd', 'manifest.json' "$stage\Job Finder Setup\"
Compress-Archive -Path "$stage\Job Finder Setup" -DestinationPath $zip

git add -A
git commit -q -m "Release $Version$(if ($Note) { ": $Note" })"
git tag "v$Version"
git push -q origin main --tags
if ($LASTEXITCODE) { throw 'git push failed' }
gh release create "v$Version" $zip --title "Job Finder $Version" --notes $(if ($Note) { $Note } else { "Version $Version" }) --latest | Out-Null
if ($LASTEXITCODE) { throw 'creating the GitHub release failed' }
Remove-Item $stage -Recurse -Force -ErrorAction SilentlyContinue
Write-Host "Published $Version." -ForegroundColor Green
Write-Host 'New installs: https://github.com/MarcVitantonio/job-finder/releases/latest/download/Job-Finder-Setup.zip'

# GitHub can take a few minutes to serve the new files; wait for it so you know it is live.
Write-Host 'Waiting for GitHub to serve it' -NoNewline
for ($i = 0; $i -lt 40; $i++) {
  try {
    $live = (Invoke-RestMethod "https://raw.githubusercontent.com/MarcVitantonio/job-finder/main/manifest.json?t=$([DateTime]::UtcNow.Ticks)").version
    if ($live -eq $Version) { Write-Host "`nLive: installed copies update to $Version the next time Job Finder opens." -ForegroundColor Green; return }
  } catch {}
  Write-Host '.' -NoNewline; Start-Sleep -Seconds 10
}
Write-Host "`nPushed, but GitHub is still serving the old version. It usually catches up within 5 minutes."
