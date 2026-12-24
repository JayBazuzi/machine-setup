# One-line entry point. In any PowerShell prompt on a fresh Windows machine, run:
#   Invoke-WebRequest -UseBasicParsing https://raw.githubusercontent.com/JayBazuzi/machine-setup/HEAD/bootstrap.ps1 | Invoke-Expression
#
# This runs inside your own shell (through Invoke-Expression), so it must never call `exit`: that would close your shell.

$ErrorActionPreference = 'Stop'

$work = (New-Item -ItemType Directory -Path (Join-Path $env:TEMP "machine-setup-$([guid]::NewGuid())")).FullName

# The branch whose files are downloaded: the default branch, unless $env:MACHINE_SETUP_BRANCH names another.
# To test a branch, fetch this script from that branch too:
#   $env:MACHINE_SETUP_BRANCH = 'my-branch'
#   Invoke-WebRequest -UseBasicParsing https://raw.githubusercontent.com/JayBazuzi/machine-setup/refs/heads/my-branch/bootstrap.ps1 | Invoke-Expression
$zipPath = if ($env:MACHINE_SETUP_BRANCH) { "refs/heads/$env:MACHINE_SETUP_BRANCH" } else { 'HEAD' }
$zipUri = "https://github.com/JayBazuzi/machine-setup/archive/$zipPath.zip"

$zip = Join-Path $work 'repo.zip'
Write-Output "Downloading $zipUri"
Invoke-WebRequest -UseBasicParsing -Uri $zipUri -OutFile $zip
Expand-Archive -Path $zip -DestinationPath $work -Force
$setup = Join-Path (Get-ChildItem -Path $work -Directory | Select-Object -First 1).FullName 'setup.ps1'

Write-Output 'Starting setup in an elevated window. Approve the administrator prompt to continue.'
$shell = (Get-Process -Id $PID).Path
$process = Start-Process -FilePath $shell -Verb RunAs -Wait -PassThru -ArgumentList @(
    '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$setup`"")

Write-Output "Setup exit code: $($process.ExitCode). Logs: $(Join-Path $env:ProgramData 'machine-setup\logs')"

# Per-user settings run here, not elevated, so they stay yours to change later without admin rights.
& $shell -NoProfile -ExecutionPolicy Bypass -File (Join-Path (Split-Path $setup) 'user-setup.ps1')
Write-Output "User setup exit code: $LASTEXITCODE. Logs: $(Join-Path $env:LOCALAPPDATA 'machine-setup\logs')"
