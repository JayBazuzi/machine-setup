# Machine-wide setup. Run by bootstrap.ps1, elevated. Safe to run again: WinGet skips packages that are already installed.
# Only what cannot be done without admin rights belongs here; everything else goes in user-setup.ps1.

$ErrorActionPreference = 'Stop'

Start-Transcript

Write-Output "Machine setup started."
Write-Output "Architecture: $env:PROCESSOR_ARCHITECTURE"

winget import --import-file (Join-Path $PSScriptRoot 'packages.json') --no-upgrade --accept-package-agreements --accept-source-agreements
$exitCode = $LASTEXITCODE

Set-Service -Name Audiosrv -StartupType Automatic
Stop-Transcript | Out-Null
Read-Host 'Press Enter to close this window'

exit $exitCode
