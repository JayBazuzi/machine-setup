# Machine setup. Run by bootstrap.ps1, elevated. Safe to run again: it installs only what is missing.

$ErrorActionPreference = 'Stop'

$logDir = Join-Path $env:ProgramData 'machine-setup\logs'
New-Item -ItemType Directory -Path $logDir -Force | Out-Null
$logFile = Join-Path $logDir ("setup-{0:yyyyMMdd-HHmmss}.log" -f (Get-Date))
Start-Transcript -Path $logFile | Out-Null

$installed = @()
$skipped = @()
$failed = @()

function Test-WinGetUsable {
    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) { return $false }
    winget source list --accept-source-agreements *> $null
    return ($LASTEXITCODE -eq 0)
}

function Test-PackageInstalled {
    param([string] $Id)
    winget list --id $Id --exact --accept-source-agreements *> $null
    return ($LASTEXITCODE -eq 0)
}

Write-Output "Machine setup started. Log: $logFile"
Write-Output "Architecture: $env:PROCESSOR_ARCHITECTURE"

if (-not (Test-WinGetUsable)) {
    Write-Output 'WinGet is missing or not working. Install or repair App Installer from the Microsoft Store, then run this again.'
    Stop-Transcript | Out-Null
    Read-Host 'Press Enter to close this window'
    exit 1
}

$packages = Get-Content -Raw -Path (Join-Path $PSScriptRoot 'packages.json') | ConvertFrom-Json

foreach ($package in $packages) {
    if (Test-PackageInstalled -Id $package.id) {
        Write-Output "Already installed: $($package.name)"
        $skipped += $package.name
        continue
    }
    Write-Output "Installing: $($package.name) ($($package.id))"
    winget install --id $package.id --exact --scope machine --silent --accept-package-agreements --accept-source-agreements
    if ($LASTEXITCODE -eq 0) {
        $installed += $package.name
    }
    else {
        Write-Output "FAILED: $($package.name) (exit code $LASTEXITCODE)"
        $failed += $package.name
    }
}

Write-Output ''
Write-Output "Installed: $($installed -join ', ')"
Write-Output "Already present: $($skipped -join ', ')"
Write-Output "Failed: $($failed -join ', ')"
Stop-Transcript | Out-Null
Read-Host 'Press Enter to close this window'

if ($failed.Count -gt 0) { exit 1 }
exit 0
