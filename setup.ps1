# Machine-wide setup. Run by bootstrap.ps1, elevated. Safe to run again: WinGet skips packages that are already installed.
# Only what cannot be done without admin rights belongs here; everything else goes in user-setup.ps1.

$ErrorActionPreference = 'Stop'

Start-Transcript

Write-Output "Machine setup started."
Write-Output "Architecture: $env:PROCESSOR_ARCHITECTURE"

winget import --import-file (Join-Path $PSScriptRoot 'packages.json') --no-upgrade --accept-package-agreements --accept-source-agreements
$exitCode = $LASTEXITCODE

# mise (installed in user-setup.ps1) depends on the Visual C++ runtime for this machine's architecture. Installing it
# here means WinGet doesn't have to ask for administrator rights during the user setup.
$architecture = if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { 'arm64' } else { 'x64' }
winget install --id "Microsoft.VCRedist.2015+.$architecture" --exact --source winget --no-upgrade --accept-package-agreements --accept-source-agreements
# WinGet returns this code when the package is already installed.
$alreadyInstalled = -1978335135
if ($exitCode -eq 0 -and $LASTEXITCODE -notin 0, $alreadyInstalled) { $exitCode = $LASTEXITCODE }

Set-Service -Name Audiosrv -StartupType Automatic
Stop-Transcript | Out-Null
Read-Host 'Press Enter to close this window'

exit $exitCode
