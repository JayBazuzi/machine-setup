# Per-user setup. Run by bootstrap.ps1 after setup.ps1, NOT elevated: everything here belongs to you,
# so you can change it later without admin rights. Safe to run again.

$ErrorActionPreference = 'Stop'
# Windows PowerShell's progress bar makes Invoke-WebRequest downloads much slower.
$ProgressPreference = 'SilentlyContinue'

$logDir = Join-Path $env:LOCALAPPDATA 'machine-setup\logs'
New-Item -ItemType Directory -Path $logDir -Force | Out-Null
$logFile = Join-Path $logDir ("user-setup-{0:yyyyMMdd-HHmmss}.log" -f (Get-Date))
Start-Transcript -Path $logFile | Out-Null

Write-Output "User setup started. Log: $logFile"

# Let your own scripts run in Windows PowerShell from now on (CurrentUser scope, RemoteSigned).
# This writes the registry value that Set-ExecutionPolicy -Scope CurrentUser writes. Set-ExecutionPolicy itself
# can't be used here: this script runs with -ExecutionPolicy Bypass, so it saves the setting and then raises a
# terminating error that -ErrorAction does not suppress (https://github.com/PowerShell/PowerShell/issues/12032).
$policyKey = 'HKCU:\Software\Microsoft\PowerShell\1\ShellIds\Microsoft.PowerShell'
if (-not (Test-Path $policyKey)) { New-Item -Path $policyKey -Force | Out-Null }
Set-ItemProperty -Path $policyKey -Name ExecutionPolicy -Value RemoteSigned

# On a machine where you are always elevated (UAC off, or the built-in Administrator account), this script runs as
# admin too. WinGet refuses some per-user installs from an admin window, so there everything installs machine-wide.
$packages = Join-Path $PSScriptRoot 'user-packages.json'
$identity = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
if ($identity.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Warning 'This window has administrator rights, so per-user packages are installed machine-wide instead.'
    $list = Get-Content -Path $packages -Raw | ConvertFrom-Json
    # PowerShell 7 is left as it is: it ships only as an MSIX package now, which installs per user without
    # elevation and has no machine-scope installer for WinGet to pick.
    foreach ($package in $list.Sources.Packages | Where-Object PackageIdentifier -ne 'Microsoft.PowerShell') {
        $package | Add-Member -NotePropertyName Scope -NotePropertyValue machine -Force
    }
    $packages = Join-Path $PSScriptRoot 'user-packages.machine.json'
    $list | ConvertTo-Json -Depth 10 | Set-Content -Path $packages
}

# --ignore-unavailable: without it, one package WinGet can't find stops the whole import before anything installs.
winget import --import-file $packages --ignore-unavailable --no-upgrade --accept-package-agreements --accept-source-agreements
if ($LASTEXITCODE -ne 0) { Write-Warning "winget import of per-user packages failed (exit code $LASTEXITCODE). See above for which." }

# Pick up PATH changes from the installs above.
$env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')

# Git identity, unless it is already set
if (-not (Get-Command git -ErrorAction SilentlyContinue)) {
    Write-Warning 'Git is not installed, so your Git name and email were not set. Run this setup again once Git installs.'
}
else {
    $examples = @{ 'user.name' = 'Ada Lovelace'; 'user.email' = 'ada@example.com' }
    foreach ($key in 'user.name', 'user.email') {
        if (-not (git config --global $key)) {
            git config --global $key (Read-Host "Git $key (for example, $($examples[$key]))")
        }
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

# Delete annoying Windows notification sounds
Remove-Item -Path HKCU:\AppEvents\Schemes -Recurse -ErrorAction SilentlyContinue

$explorerAdvanced = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
# Show seconds in the clock so screen sharing latency is obvious to all
Set-ItemProperty -Path $explorerAdvanced -Name ShowSecondsInSystemClock -Value 1
# Open new Explorer windows to This PC instead of Quick Access
Set-ItemProperty -Path $explorerAdvanced -Name LaunchTo -Value 1

# VS Code extensions and settings. Existing settings are left alone.
if (-not (Get-Command code -ErrorAction SilentlyContinue)) {
    Write-Warning 'VS Code is not installed, so its extensions were not installed. Run this setup again once VS Code installs.'
}
else {
    # One call for all of them, so VS Code starts (and prints its startup warnings) only once.
    $extensions = @(
        'wmaurer.change-case'
        'streetsidesoftware.code-spell-checker'
        'ryu1kn.partial-diff'
        'ms-vscode.powershell'
        'mohsen1.prettify-json'
        'vscode-icons-team.vscode-icons'
    )
    code ($extensions | ForEach-Object { '--install-extension'; $_ })
}

$vscodeSettings = Join-Path $env:APPDATA 'Code\User\settings.json'
if (Test-Path $vscodeSettings) {
    Write-Output "Keeping existing VS Code settings: $vscodeSettings"
}
else {
    New-Item -ItemType Directory -Path (Split-Path $vscodeSettings) -Force | Out-Null
    Copy-Item -Path (Join-Path $PSScriptRoot 'vscode-settings.json') -Destination $vscodeSettings
}

# Claude Code, with Anthropic's native installer: it installs per user without admin rights, supports x64 and
# ARM64, and keeps itself up to date (a WinGet install would not). Run in its own process so an `exit` in the
# installer can't end this script.
if (-not (Test-Path (Join-Path $env:USERPROFILE '.local\bin\claude.exe'))) {
    & (Get-Process -Id $PID).Path -NoProfile -ExecutionPolicy Bypass -Command 'Invoke-RestMethod https://claude.ai/install.ps1 | Invoke-Expression'
    if ($LASTEXITCODE -ne 0) { Write-Warning "Claude Code install failed (exit code $LASTEXITCODE)" }
}

# The Claude Code installer doesn't always put its folder on PATH, so add it to your user PATH if it's missing.
# The registry is used directly so entries such as %USERPROFILE%\... stay unexpanded.
$claudeBin = Join-Path $env:USERPROFILE '.local\bin'
$environmentKey = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Environment', $true)
$userPath = $environmentKey.GetValue('Path', '', [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
$entries = @($userPath -split ';' | Where-Object { $_ })
$present = $entries | Where-Object {
    [Environment]::ExpandEnvironmentVariables($_).TrimEnd('\') -eq $claudeBin
}
if (-not $present) {
    # Written as %USERPROFILE%\.local\bin, so the entry still works if the profile folder moves or is renamed.
    $environmentKey.SetValue('Path', (($entries + '%USERPROFILE%\.local\bin') -join ';'), [Microsoft.Win32.RegistryValueKind]::ExpandString)
    $env:Path += ";$claudeBin"
    # Tell Explorer the environment changed, so terminals opened from now on see the new PATH.
    Add-Type -Namespace MachineSetup -Name NativeMethods -MemberDefinition @'
[DllImport("user32.dll", SetLastError = true, CharSet = CharSet.Auto)]
public static extern IntPtr SendMessageTimeout(IntPtr hWnd, uint Msg, UIntPtr wParam, string lParam,
    uint fuFlags, uint uTimeout, out UIntPtr lpdwResult);
'@
    $result = [UIntPtr]::Zero
    [MachineSetup.NativeMethods]::SendMessageTimeout([IntPtr]0xffff, 0x1A, [UIntPtr]::Zero, 'Environment', 2, 5000,
        [ref]$result) | Out-Null
    Write-Output "Added $claudeBin to your user PATH"
}
$environmentKey.Close()

# MobTime is not in WinGet: install the latest release's MSI, unless it is already installed.
if (-not (Test-Path (Join-Path $env:LOCALAPPDATA 'MobTime\MobTime.exe'))) {
    $msiUrl = (Invoke-RestMethod -Uri 'https://api.github.com/repos/GreatWebGuy/MobTime/releases/latest').assets |
        Where-Object { $_.name -like '*.msi' } | Select-Object -First 1 -ExpandProperty browser_download_url
    $msi = Join-Path $env:TEMP 'MobTime.msi'
    Invoke-WebRequest -UseBasicParsing -Uri $msiUrl -OutFile $msi
    Start-Process -FilePath msiexec -Wait -ArgumentList '/i', "`"$msi`"", '/qr'
}
Stop-Transcript | Out-Null
