# Machine-wide setup. Run by bootstrap.ps1, elevated. Safe to run again: WinGet skips packages that are already installed.
# Only what cannot be done without admin rights belongs here; everything else goes in user-setup.ps1.

$ErrorActionPreference = 'Stop'

$logDir = Join-Path $env:ProgramData 'machine-setup\logs'
New-Item -ItemType Directory -Path $logDir -Force | Out-Null
$logFile = Join-Path $logDir ("setup-{0:yyyyMMdd-HHmmss}.log" -f (Get-Date))
Start-Transcript -Path $logFile | Out-Null

try {
    Write-Output "Machine setup started. Log: $logFile"
    Write-Output "Architecture: $env:PROCESSOR_ARCHITECTURE"

    if (-not (Get-Command winget -ErrorAction SilentlyContinue)) {
        Write-Output 'WinGet is missing. Install or repair App Installer from the Microsoft Store, then run this again.'
        $exitCode = 1
    }
    else {
        winget import --import-file (Join-Path $PSScriptRoot 'packages.json') --no-upgrade --accept-package-agreements --accept-source-agreements
        $exitCode = $LASTEXITCODE
        Set-Service -Name Audiosrv -StartupType Automatic
    }
}
finally {
    Stop-Transcript | Out-Null
    Read-Host 'Press Enter to close this window'
}

exit $exitCode
