# Removes Job Finder (Settings > Apps > Job Finder > Uninstall).
# Keyword groups in %APPDATA%\Job Finder are kept, so a reinstall picks up where it left off.
Add-Type -AssemblyName System.Windows.Forms
$ans = [System.Windows.Forms.MessageBox]::Show('Remove Job Finder from this PC?', 'Job Finder', 'YesNo', 'Question')
if ($ans -ne 'Yes') { return }
$AppDir = $PSScriptRoot
Set-Location $env:TEMP
foreach ($dir in [Environment]::GetFolderPath('Desktop'), [Environment]::GetFolderPath('Programs')) {
  Remove-Item (Join-Path $dir 'Job Finder.lnk') -Force -ErrorAction SilentlyContinue
}
Remove-Item 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\JobFinder' -Recurse -Force -ErrorAction SilentlyContinue
Remove-Item $AppDir -Recurse -Force -ErrorAction SilentlyContinue
[void][System.Windows.Forms.MessageBox]::Show('Job Finder was removed.', 'Job Finder')
