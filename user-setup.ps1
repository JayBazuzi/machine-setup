# Per-user setup. Run by bootstrap.ps1 after setup.ps1, NOT elevated: everything here belongs to you,
# so you can change it later without admin rights. Safe to run again.

$ErrorActionPreference = 'Stop'

$logDir = Join-Path $env:LOCALAPPDATA 'machine-setup\logs'
New-Item -ItemType Directory -Path $logDir -Force | Out-Null
$logFile = Join-Path $logDir ("user-setup-{0:yyyyMMdd-HHmmss}.log" -f (Get-Date))
Start-Transcript -Path $logFile | Out-Null

try {
    Write-Output "User setup started. Log: $logFile"

    Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned -Force

    winget import --import-file (Join-Path $PSScriptRoot 'user-packages.json') --no-upgrade --accept-package-agreements --accept-source-agreements
    if ($LASTEXITCODE -ne 0) { Write-Warning "winget import of per-user packages failed (exit code $LASTEXITCODE)" }

    # Pick up PATH changes from the installs above.
    $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')

    # Git identity, unless it is already set
    foreach ($key in 'user.name', 'user.email') {
        if (-not (git config --global $key)) {
            git config --global $key (Read-Host "Git $key")
        }
    }

    # posh-git, loaded from your profile
    if (-not (Get-Module -ListAvailable -Name posh-git)) {
        Install-Module -Name posh-git -Scope CurrentUser -Force
    }
    $profilePath = $PROFILE.CurrentUserAllHosts
    if (-not (Test-Path $profilePath)) { New-Item -ItemType File -Path $profilePath -Force | Out-Null }
    if (-not (Select-String -Path $profilePath -SimpleMatch 'Import-Module posh-git' -Quiet)) {
        Add-Content -Path $profilePath -Value 'Import-Module posh-git'
    }

    # mise, activated from your profile. This must come after posh-git, because mise wraps the prompt that posh-git defines.
    # Windows PowerShell 5.1 would otherwise print a warning at every startup.
    if (-not (Select-String -Path $profilePath -SimpleMatch 'mise activate pwsh' -Quiet)) {
        Add-Content -Path $profilePath -Value @(
            '$env:MISE_PWSH_CHPWD_WARNING = 0'
            '(& mise activate pwsh) | Out-String | Invoke-Expression'
        )
    }

    # Delete annoying Windows notification sounds
    Remove-Item -Path HKCU:\AppEvents\Schemes -Recurse -ErrorAction SilentlyContinue

    $explorerAdvanced = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
    # Show seconds in the clock so screen sharing latency is obvious to all
    Set-ItemProperty -Path $explorerAdvanced -Name ShowSecondsInSystemClock -Value 1
    # Open new Explorer windows to This PC instead of Quick Access
    Set-ItemProperty -Path $explorerAdvanced -Name LaunchTo -Value 1

    # VS Code extensions and settings. Existing settings are left alone.
    @(
        'wmaurer.change-case'
        'streetsidesoftware.code-spell-checker'
        'ryu1kn.partial-diff'
        'ms-vscode.powershell'
        'mohsen1.prettify-json'
        'vscode-icons-team.vscode-icons'
    ) | ForEach-Object { code --install-extension $_ }

    $vscodeSettings = Join-Path $env:APPDATA 'Code\User\settings.json'
    if (Test-Path $vscodeSettings) {
        Write-Output "Keeping existing VS Code settings: $vscodeSettings"
    }
    else {
        New-Item -ItemType Directory -Path (Split-Path $vscodeSettings) -Force | Out-Null
        Copy-Item -Path (Join-Path $PSScriptRoot 'vscode-settings.json') -Destination $vscodeSettings
    }

    # MobTime is not in WinGet: install the latest release's MSI, unless it is already installed.
    if (-not (Test-Path (Join-Path $env:LOCALAPPDATA 'MobTime\MobTime.exe'))) {
        $msiUrl = (Invoke-RestMethod -Uri 'https://api.github.com/repos/GreatWebGuy/MobTime/releases/latest').assets |
            Where-Object { $_.name -like '*.msi' } | Select-Object -First 1 -ExpandProperty browser_download_url
        $msi = Join-Path $env:TEMP 'MobTime.msi'
        Invoke-WebRequest -UseBasicParsing -Uri $msiUrl -OutFile $msi
        Start-Process -FilePath msiexec -Wait -ArgumentList '/i', "`"$msi`"", '/qr'
    }
}
finally {
    Stop-Transcript | Out-Null
}
