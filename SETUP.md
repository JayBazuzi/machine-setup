# Setup with plain DSC v3 (untested)

    winget install Microsoft.DSC

In an elevated PowerShell:

    dsc config set --file machine.dsc.yaml

In a non-elevated PowerShell:

    dsc config set --file user.dsc.yaml
    .\extras.ps1

Preview without changing anything: `dsc config test --file <file>`

Not carried over from windows.ps1: default browser, taskbar pinning, win-no-annoy.
