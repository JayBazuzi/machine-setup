# One-line entry point. In any PowerShell prompt on a fresh Windows machine, run:
#   Invoke-WebRequest -UseBasicParsing https://raw.githubusercontent.com/JayBazuzi/machine-setup/HEAD/bootstrap.ps1 | Invoke-Expression
#
# This runs inside your own shell (through Invoke-Expression), so it must never call `exit`: that would close your shell.

$ErrorActionPreference = 'Stop'

# The branch whose files are downloaded. It must match the branch this script was fetched from.
# Set $env:MACHINE_SETUP_BRANCH first to use another branch. Change the default to 'HEAD' when this branch is merged.
$branch = if ($env:MACHINE_SETUP_BRANCH) { $env:MACHINE_SETUP_BRANCH } else { 'bootstrap-skeleton' }

Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

$work = Join-Path $env:TEMP 'machine-setup'
if (Test-Path $work) { Remove-Item $work -Recurse -Force }
New-Item -ItemType Directory -Path $work | Out-Null

$zip = Join-Path $work 'repo.zip'
$zipPath = if ($branch -eq 'HEAD') { 'HEAD' } else { "refs/heads/$branch" }
$zipUri = "https://github.com/JayBazuzi/machine-setup/archive/$zipPath.zip"
Write-Output "Downloading $zipUri"
Invoke-WebRequest -UseBasicParsing -Uri $zipUri -OutFile $zip
Expand-Archive -Path $zip -DestinationPath $work -Force
$setup = Join-Path (Get-ChildItem -Path $work -Directory | Select-Object -First 1).FullName 'setup.ps1'

if (-not (Test-Path $setup)) {
    Write-Warning "setup.ps1 was not found in branch '$branch'. Nothing was installed."
    return
}

Write-Output 'Starting setup in an elevated window. Approve the administrator prompt to continue.'
$shell = (Get-Process -Id $PID).Path
$process = Start-Process -FilePath $shell -Verb RunAs -Wait -PassThru -ArgumentList @(
    '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$setup`"")

if ($process.ExitCode -eq 0) {
    Write-Output 'Setup finished.'
}
else {
    Write-Warning "Setup failed (exit code $($process.ExitCode)). Logs: $(Join-Path $env:ProgramData 'machine-setup\logs')"
}
