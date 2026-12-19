# One-line entry point. In any PowerShell prompt on a fresh Windows machine, run:
#   irm https://raw.githubusercontent.com/JayBazuzi/machine-setup/HEAD/bootstrap.ps1 | iex
#
# Does three things only: allows scripts for this process and forces TLS 1.2,
# relaunches itself elevated if needed, then downloads the repo at HEAD and runs setup.ps1.

$ErrorActionPreference = 'Stop'

Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass -Force
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

$isElevated = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)

if (-not $isElevated) {
    # iex cannot relaunch itself, so write this script to a temp file first.
    $self = $PSCommandPath
    if (-not $self) {
        $self = Join-Path $env:TEMP 'machine-setup-bootstrap.ps1'
        Set-Content -Path $self -Value $MyInvocation.MyCommand.Definition -Encoding UTF8
    }
    $process = Start-Process -FilePath powershell.exe -Verb RunAs -Wait -PassThru -ArgumentList @(
        '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$self`"")
    exit $process.ExitCode
}

$work = Join-Path $env:TEMP 'machine-setup'
if (Test-Path $work) { Remove-Item $work -Recurse -Force }
New-Item -ItemType Directory -Path $work | Out-Null

$zip = Join-Path $work 'repo.zip'
Invoke-WebRequest -UseBasicParsing -Uri 'https://github.com/JayBazuzi/machine-setup/archive/HEAD.zip' -OutFile $zip
Expand-Archive -Path $zip -DestinationPath $work -Force
$repo = Get-ChildItem -Path $work -Directory | Select-Object -First 1

& (Join-Path $repo.FullName 'setup.ps1')
exit $LASTEXITCODE
