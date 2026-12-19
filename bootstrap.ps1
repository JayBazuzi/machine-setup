# One-line entry point. In any PowerShell prompt on a fresh Windows machine, run:
#   irm https://raw.githubusercontent.com/JayBazuzi/machine-setup/HEAD/bootstrap.ps1 | iex
#
# Does three things only: allows scripts for this process and forces TLS 1.2,
# downloads the repo at HEAD, then runs setup.ps1 elevated.

$ErrorActionPreference = 'Stop'

Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

$work = Join-Path $env:TEMP 'machine-setup'
if (Test-Path $work) { Remove-Item $work -Recurse -Force }
New-Item -ItemType Directory -Path $work | Out-Null

$zip = Join-Path $work 'repo.zip'
Invoke-WebRequest -UseBasicParsing -Uri 'https://github.com/JayBazuzi/machine-setup/archive/HEAD.zip' -OutFile $zip
Expand-Archive -Path $zip -DestinationPath $work -Force
$setup = Join-Path (Get-ChildItem -Path $work -Directory | Select-Object -First 1).FullName 'setup.ps1'

$isElevated = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

if ($isElevated) {
    & $setup
    exit $LASTEXITCODE
}

$shell = (Get-Process -Id $PID).Path
$process = Start-Process -FilePath $shell -Verb RunAs -Wait -PassThru -ArgumentList @(
    '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$setup`"")
exit $process.ExitCode
