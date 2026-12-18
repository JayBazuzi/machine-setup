# Setup with WinGet Configuration

From a non-elevated PowerShell, in a copy of this folder:

    winget configure -f configuration.winget
    .\extras.ps1

Preview without changing anything: `winget configure show -f configuration.winget`

Not carried over from windows.ps1: default browser, taskbar pinning, win-no-annoy.
