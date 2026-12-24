# One-line entry point. In any PowerShell prompt on a fresh Windows machine, run:
#   Invoke-WebRequest -UseBasicParsing https://raw.githubusercontent.com/JayBazuzi/machine-setup/HEAD/bootstrap.ps1 | Invoke-Expression
#
# This runs inside your own shell (through Invoke-Expression), so it must never call `exit`: that would close your shell.

$ErrorActionPreference = 'Stop'

$work = (New-Item -ItemType Directory -Path (Join-Path $env:TEMP "machine-setup-$([guid]::NewGuid())")).FullName

$zip = Join-Path $work 'repo.zip'
Invoke-WebRequest -UseBasicParsing -Uri 'https://github.com/JayBazuzi/machine-setup/archive/HEAD.zip' -OutFile $zip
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
