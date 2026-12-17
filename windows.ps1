# To run this script, in a **non-elevated** PowerShell prompt run:
#   PS> iwr -useb https://raw.githubusercontent.com/JayBazuzi/machine-setup/main/windows.ps1 | iex
# On some machines you may need to enable script execution:
#   PS> Set-ExecutionPolicy RemoteSigned

# Install mise for the current user. WinGet is provided by App Installer on
# supported Windows versions; mise uses it to install the machine-wide apps.
irm https://mise.run/powershell | iex

$misePath = Join-Path $env:LOCALAPPDATA "mise\bin\mise.exe"
if (-not (Test-Path $misePath)) {
    throw "mise was not installed where expected: $misePath"
}

& $misePath bootstrap --from https://github.com/JayBazuzi/machine-setup.git --yes

# posh-git is a PowerShell module, rather than a desktop application.
Install-Module -Name posh-git -Scope CurrentUser -Force

Set-Alias github (Join-Path $env:LOCALAPPDATA "GitHubDesktop\bin\github.bat")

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
) | % { & (Join-Path $env:ProgramFiles "Microsoft VS Code\bin\code.cmd") --install-extension $_ }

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
'@ | Out-File -Encoding ASCII (Join-Path $env:APPDATA "Code\User\settings.json")

$ProgressPreference = 'SilentlyContinue'
$mobtimeMsiUrl = (Invoke-RestMethod https://api.github.com/repos/GreatWebGuy/MobTime/releases/latest).assets |
    Where-Object { $_.name -like '*.msi' } | Select-Object -First 1 -ExpandProperty browser_download_url
Invoke-WebRequest $mobtimeMsiUrl -O MobTime.msi
./MobTime.msi /qr

& (Join-Path $env:ProgramFiles "Google\Chrome\Application\chrome.exe") https://app.mindmup.com/map/new
