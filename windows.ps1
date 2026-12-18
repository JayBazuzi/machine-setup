# To run this script, in a **non-elevated** PowerShell prompt run:
#   PS> iwr -useb https://raw.githubusercontent.com/JayBazuzi/machine-setup/winget-configuration/windows.ps1 | iex

$base = 'https://raw.githubusercontent.com/JayBazuzi/machine-setup/winget-configuration'
$dir = New-Item -ItemType Directory -Force "$env:TEMP\machine-setup"

function Update-Path {
    $env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')
}

Start-Process -Verb RunAs -Wait powershell 'Set-ExecutionPolicy RemoteSigned -Force'

Invoke-WebRequest -UseBasicParsing "$base/configuration.winget" -OutFile "$dir\configuration.winget" -ErrorAction Stop
winget configure -f "$dir\configuration.winget" --accept-configuration-agreements
if ($LASTEXITCODE) { throw "winget configure failed with exit code $LASTEXITCODE" }

Update-Path

# Prompt for git identity, unless it is already set
if (-not (git config --global user.name))  { git config --global user.name  (Read-Host 'Git user.name') }
if (-not (git config --global user.email)) { git config --global user.email (Read-Host 'Git user.email') }

Install-Module posh-git -Scope CurrentUser -Force

'wmaurer.change-case', 'streetsidesoftware.code-spell-checker', 'ryu1kn.partial-diff',
'ms-vscode.powershell', 'mohsen1.prettify-json', 'vscode-icons-team.vscode-icons' |
    ForEach-Object { code --install-extension $_ }

New-Item -ItemType Directory -Force $env:APPDATA\Code\User | Out-Null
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

# MobTime is not in WinGet
$ProgressPreference = 'SilentlyContinue'
$msi = (Invoke-RestMethod https://api.github.com/repos/GreatWebGuy/MobTime/releases/latest).assets |
    Where-Object name -like '*.msi' | Select-Object -First 1 -ExpandProperty browser_download_url
Invoke-WebRequest -UseBasicParsing $msi -OutFile $env:TEMP\MobTime.msi
Start-Process -Wait msiexec "/i `"$env:TEMP\MobTime.msi`" /qr"

# delete annoying Windows notification sounds
Remove-Item -ErrorAction SilentlyContinue -Recurse HKCU:\AppEvents\Schemes
