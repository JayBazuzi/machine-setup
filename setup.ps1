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

        # Node.js brings its own npm; update that npm in place to the latest release. Without --prefix, npm on
        # Windows would install the new npm under %APPDATA%\npm, which comes after the Node folder on PATH, so the
        # old npm would keep running. The Node folder is under Program Files, so this needs elevation.
        $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')
        $node = Get-Command node -ErrorAction SilentlyContinue
        if (-not $node) {
            Write-Warning 'Node.js is not on PATH, so npm was not updated'
            $exitCode = 1
        }
        else {
            npm install --global --prefix (Split-Path $node.Source) npm@latest
            if ($LASTEXITCODE -ne 0) {
                Write-Warning "npm update failed (exit code $LASTEXITCODE)"
                $exitCode = $LASTEXITCODE
            }
        }

        Set-Service -Name Audiosrv -StartupType Automatic
    }
}
finally {
    Stop-Transcript | Out-Null
    Read-Host 'Press Enter to close this window'
}

exit $exitCode
