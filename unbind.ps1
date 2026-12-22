$ErrorActionPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$restore = Join-Path $env:LOCALAPPDATA 'YukinoAntigravityLauncher\Restore-OriginalShortcuts.ps1'
if (Test-Path -LiteralPath $restore) {
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $restore
}
