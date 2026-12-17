# To run this script, in a **non-elevated** PowerShell prompt run:
#   PS> iwr -useb https://raw.githubusercontent.com/JayBazuzi/machine-setup/main/windows.ps1 | iex
# On some machines you may need to enable script execution in an **elevated** prompt:
#   PS> Set-ExecutionPolicy RemoteSigned

# Chocolatey is the package manager used by mise's Windows bootstrap backend.
Start-Process -Verb RunAs -Wait powershell 'Invoke-WebRequest -UseBasicParsing -Uri "https://community.chocolatey.org/install.ps1" | Invoke-Expression'
Import-Module "C:\ProgramData\chocolatey\helpers\chocolateyProfile.psm1"; refreshenv

Start-Process -Verb RunAs -Wait choco 'feature enable  --name=allowGlobalConfirmation'
Start-Process -Verb RunAs -Wait choco 'feature disable --name=showDownloadProgress'

# Keep the one package that needs a Chocolatey-specific option outside mise.
Start-Process -Verb RunAs -Wait choco 'install googlechrome --ignore-checksums'

# Install mise to a machine-wide location so the elevated bootstrap process can
# use it even when UAC prompts for credentials for a different administrator.
$miseInstallScript = Join-Path $env:TEMP "install-mise.ps1"
@'
$env:MISE_INSTALL_PATH = Join-Path $env:ProgramData 'mise\mise.exe'
$env:MISE_INSTALL_MODIFY_PATH = '0'
New-Item -ItemType Directory -Force (Split-Path $env:MISE_INSTALL_PATH) | Out-Null
irm https://mise.run/powershell | iex
'@ | Set-Content -Encoding UTF8 $miseInstallScript

Start-Process -Verb RunAs -Wait powershell "-NoProfile -ExecutionPolicy Bypass -File `"$miseInstallScript`""
Remove-Item $miseInstallScript

$misePath = Join-Path $env:ProgramData "mise\mise.exe"
Start-Process -Verb RunAs -Wait $misePath "bootstrap --from https://github.com/JayBazuzi/machine-setup.git --yes"

SetDefaultBrowser.exe chrome
Set-Alias github $env:LOCALAPPDATA\GitHubDesktop\bin\github.bat

# delete annoying Windows notification sounds
Remove-Item -ErrorAction SilentlyContinue -Recurse HKCU:\AppEvents\Schemes
Set-Service Audiosrv -StartupType Automatic

# Show seconds in the clock so screen sharing latency is obvious to all
Set-ItemProperty HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced ShowSecondsInSystemClock 1
# Open new explorer windows to This PC instead of Quick Access
Set-ItemProperty HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced LaunchTo 1

@(
    'wmaurer.change-case'
    'streetsidesoftware.code-spell-checker'
    'ryu1kn.partial-diff'
    'ms-vscode.powershell'
    'mohsen1.prettify-json'
    'vscode-icons-team.vscode-icons'
) | % { & "C:\Program Files\Microsoft VS Code\bin\code.cmd" --install-extension $_ }

@'
{
    "diffEditor.ignoreTrimWhitespace": true,
    "diffEditor.renderSideBySide": false,

    "editor.minimap.enabled": true,
    "editor.renderControlCharacters": true,
    "editor.renderWhitespace": "all",
    "editor.bracketPairColorization.enabled": true,

    "git.autofetch": true,
    "git.autofetchPeriod": 1,
    "git.enableSmartCommit": true,
    "git.fetchOnPull": true,

    "workbench.iconTheme": "vscode-icons",
    "workbench.startupEditor": "newUntitledFile",

    "files.autoSaveDelay": 100,
    "files.autoSave": "afterDelay"
}
'@ | Out-File -Encoding ASCII $env:APPDATA\Code\User\settings.json

$ProgressPreference = 'SilentlyContinue'
$mobtimeMsiUrl = (Invoke-RestMethod https://api.github.com/repos/GreatWebGuy/MobTime/releases/latest).assets |
    Where-Object { $_.name -like '*.msi' } | Select-Object -First 1 -ExpandProperty browser_download_url
Invoke-WebRequest $mobtimeMsiUrl -O MobTime.msi
./MobTime.msi /qr

& "${env:ProgramFiles}\Google\Chrome\Application\chrome.exe" https://app.mindmup.com/map/new

# Clean up the task bar
Start-Process -Verb RunAs -Wait choco 'install taskbar-winconfig --params "/CORTANA:no /INK:no /PEOPLE:no /TASKVIEW:no /KEYBOARD:no"'
Start-Process -Verb RunAs -Wait choco 'uninstall taskbar-winconfig'
