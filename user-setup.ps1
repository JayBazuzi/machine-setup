# Per-user setup. Run by bootstrap.ps1 after setup.ps1, NOT elevated: everything here belongs to you,
# so you can change it later without admin rights. Safe to run again.

$ErrorActionPreference = 'Stop'
# Windows PowerShell's progress bar makes Invoke-WebRequest downloads much slower.
$ProgressPreference = 'SilentlyContinue'

Start-Transcript

Write-Output "User setup started."

# Let your own scripts run in Windows PowerShell from now on (CurrentUser scope, RemoteSigned).
# This writes the registry value that Set-ExecutionPolicy -Scope CurrentUser writes. Set-ExecutionPolicy itself
# can't be used here: this script runs with -ExecutionPolicy Bypass, so it saves the setting and then raises a
# terminating error that -ErrorAction does not suppress (https://github.com/PowerShell/PowerShell/issues/12032).
$policyKey = 'HKCU:\Software\Microsoft\PowerShell\1\ShellIds\Microsoft.PowerShell'
if (-not (Test-Path $policyKey)) { New-Item -Path $policyKey -Force | Out-Null }
Set-ItemProperty -Path $policyKey -Name ExecutionPolicy -Value RemoteSigned

# The Claude Code installer (later in this script) doesn't add its folder to PATH, so add it here, on the first run
# only. Doing it before the WinGet installs means their PATH refresh below picks it up for this script too.
if (-not (Test-Path "$env:USERPROFILE\.local\bin\claude.exe")) {
    $key = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Environment', $true)
    $oldPath = $key.GetValue('Path', '', 'DoNotExpandEnvironmentNames')
    $key.SetValue('Path', "$oldPath;%USERPROFILE%\.local\bin", 'ExpandString')
}

$packages = Join-Path $PSScriptRoot 'user-packages.json'
$list = Get-Content -Path $packages -Raw | ConvertFrom-Json

# Chrome's per-user installer refuses to run when Chrome is already installed for all users: it opens that Chrome and
# reports a failure. So leave an all-users Chrome as it is.
if (Test-Path "$env:ProgramFiles\Google\Chrome\Application\chrome.exe") {
    Write-Output 'Chrome is already installed for all users, so it is skipped.'
    foreach ($source in $list.Sources) {
        $source.Packages = @($source.Packages | Where-Object PackageIdentifier -ne 'Google.Chrome.EXE')
    }
}

# On a machine where you are always elevated (UAC off, or the built-in Administrator account), this script runs as
# admin too. WinGet refuses some per-user installs from an admin window, so there everything installs machine-wide.
$identity = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
if ($identity.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Warning 'This window has administrator rights, so per-user packages are installed machine-wide instead.'
    # PowerShell 7 is left as it is: it ships only as an MSIX package now, which installs per user without
    # elevation and has no machine-scope installer for WinGet to pick.
    foreach ($package in $list.Sources.Packages | Where-Object PackageIdentifier -ne 'Microsoft.PowerShell') {
        $package | Add-Member -NotePropertyName Scope -NotePropertyValue machine -Force
    }
}
$packages = Join-Path $PSScriptRoot 'user-packages.filtered.json'
$list | ConvertTo-Json -Depth 10 | Set-Content -Path $packages

# --ignore-unavailable: without it, one package WinGet can't find stops the whole import before anything installs.
# Out-Host: in Windows Terminal the transcript only gets the last screenful of what a program writes straight to the
# window. Going through the pipeline puts all of it in the transcript. WinGet writes UTF-8.
[Console]::OutputEncoding = [Text.Encoding]::UTF8
winget import --import-file $packages --ignore-unavailable --no-upgrade --accept-package-agreements --accept-source-agreements | Out-Host
if ($LASTEXITCODE -ne 0) { Write-Warning "winget import of per-user packages failed (exit code $LASTEXITCODE). See above for which." }

# Pick up PATH changes from the installs above.
$env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')

# Update Node's own npm in place to the latest release. Without --prefix, npm would put the new npm in another
# folder that isn't on PATH, and the old one would keep running.
$nodeDir = Split-Path (Get-Command node).Source
npm install --global --prefix $nodeDir npm@latest
if ($LASTEXITCODE -ne 0) { Write-Warning "npm update failed (exit code $LASTEXITCODE)" }

# Git identity, unless it is already set
$examples = @{ 'user.name' = 'Ada Lovelace'; 'user.email' = 'ada@example.com' }
foreach ($key in 'user.name', 'user.email') {
    if (-not (git config --global $key)) {
        git config --global $key (Read-Host "Git $key (for example, $($examples[$key]))")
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
# Get-Command: your profile can be shared with a machine that doesn't have mise.
# MISE_PWSH_CHPWD_WARNING: otherwise Windows PowerShell 5.1 prints a warning at every startup.
if (-not (Select-String -Path $profilePath -SimpleMatch 'mise activate pwsh' -Quiet)) {
    Add-Content -Path $profilePath -Value @(
        'if (Get-Command mise -ErrorAction SilentlyContinue) {'
        '    $env:MISE_PWSH_CHPWD_WARNING = 0'
        '    (& mise activate pwsh) | Out-String | Invoke-Expression'
        '}'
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
# One call for all of them, so VS Code starts (and prints its startup warnings) only once.
$extensions = @(
    'wmaurer.change-case'
    'streetsidesoftware.code-spell-checker'
    'ryu1kn.partial-diff'
    'ms-vscode.powershell'
    'mohsen1.prettify-json'
    'vscode-icons-team.vscode-icons'
)
code ($extensions | ForEach-Object { '--install-extension'; $_ }) | Out-Host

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

# Claude Code settings. The installer above creates settings.json itself, so add to that file instead of skipping it.
# Settings that are already there are left alone.
$claudeSettings = Join-Path $env:USERPROFILE '.claude\settings.json'
$settings = if (Test-Path $claudeSettings) { [IO.File]::ReadAllText($claudeSettings) | ConvertFrom-Json }
if (-not $settings) { $settings = [pscustomobject]@{} }
$wanted = Get-Content -Path (Join-Path $PSScriptRoot 'claude-settings.json') -Raw | ConvertFrom-Json
foreach ($setting in $wanted.PSObject.Properties) {
    if ($settings.PSObject.Properties.Name -contains $setting.Name) {
        Write-Output "Keeping existing Claude Code setting: $($setting.Name)"
    }
    else {
        $settings | Add-Member -NotePropertyName $setting.Name -NotePropertyValue $setting.Value
    }
}
New-Item -ItemType Directory -Path (Split-Path $claudeSettings) -Force | Out-Null
# .NET, not Get-Content and Set-Content: in Windows PowerShell those don't read or write plain UTF-8.
[IO.File]::WriteAllText($claudeSettings, ($settings | ConvertTo-Json -Depth 10))

# MobTime is not in WinGet: install the latest release's MSI, unless it is already installed.
if (-not (Test-Path (Join-Path $env:LOCALAPPDATA 'MobTime\MobTime.exe'))) {
    $msiUrl = (Invoke-RestMethod -Uri 'https://api.github.com/repos/GreatWebGuy/MobTime/releases/latest').assets |
        Where-Object { $_.name -like '*.msi' } | Select-Object -First 1 -ExpandProperty browser_download_url
    $msi = Join-Path $env:TEMP 'MobTime.msi'
    Invoke-WebRequest -UseBasicParsing -Uri $msiUrl -OutFile $msi
    Start-Process -FilePath msiexec -Wait -ArgumentList '/i', "`"$msi`"", '/qr'
}
# Claude in Chrome. Chrome installs it from the Web Store the next time it starts, then asks you to enable it.
$chromeExtension = 'HKCU:\Software\Google\Chrome\Extensions\fcoeoabgfenejglbffodgkkbkcdhcgfn'
New-Item -Path $chromeExtension -Force | Out-Null
Set-ItemProperty -Path $chromeExtension -Name update_url -Value 'https://clients2.google.com/service/update2/crx'

# Open the apps that need a sign-in or first-run setup, found by their Start menu names.
$apps = 'Google Chrome', 'Claude', 'GitHub Desktop', 'Visual Studio Code', 'Beyond Compare 5'
Get-StartApps | Where-Object Name -In $apps | ForEach-Object { Start-Process "shell:AppsFolder\$($_.AppID)" }
# Let GitHub CLI handle Git's GitHub credentials, so its login below doesn't stop to ask. --force: not signed in yet.
gh auth setup-git --force --hostname github.com
if ($LASTEXITCODE -ne 0) { Write-Warning "gh auth setup-git failed (exit code $LASTEXITCODE)" }

# Claude Code and GitHub CLI sign in from a terminal: open each in its own Windows Terminal tab.
# cmd /k: a Windows Terminal that is already open looks programs up with the PATH it started with, so it can't find
# what was just installed. cmd gets this script's PATH, and keeps the tab open afterwards.
# The workflow scope lets you push changes to GitHub Actions files.
Start-Process wt -ArgumentList 'new-tab cmd /k claude ; new-tab cmd /k gh auth login --git-protocol https --hostname github.com --web --clipboard --scopes workflow'

Stop-Transcript | Out-Null
