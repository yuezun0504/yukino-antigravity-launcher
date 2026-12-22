#Requires -Version 5.1
<#
.SYNOPSIS
    Restores official Antigravity shortcuts back to pointing directly to Antigravity.exe.
#>

Set-StrictMode -Version Latest
$ErrorActionPreference = 'SilentlyContinue'

[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class ShellNotifyRestore {
    [DllImport("shell32.dll")]
    public static extern void SHChangeNotify(int wEventId, uint uFlags, IntPtr dwItem1, IntPtr dwItem2);
}
"@ -ErrorAction SilentlyContinue | Out-Null

$InstallDir = Join-Path $env:LOCALAPPDATA 'YukinoAntigravityLauncher'
$BackupPath = Join-Path $InstallDir 'shortcut-backups.json'

if (Test-Path -LiteralPath $BackupPath) {
    $wsh = New-Object -ComObject WScript.Shell
    $rawJson = Get-Content -LiteralPath $BackupPath -Raw -Encoding UTF8
    if (-not [string]::IsNullOrWhiteSpace($rawJson)) {
        $items = @($rawJson | ConvertFrom-Json)
        foreach ($item in $items) {
            if ($null -ne $item -and $item.PSObject.Properties['FullName'] -and $item.FullName -and (Test-Path -LiteralPath $item.FullName)) {
                try {
                    $sc = $wsh.CreateShortcut($item.FullName)
                    $sc.TargetPath       = [string]$item.TargetPath
                    $sc.Arguments        = [string]$item.Arguments
                    $sc.WorkingDirectory = [string]$item.WorkingDirectory
                    if (-not [string]::IsNullOrWhiteSpace([string]$item.IconLocation)) {
                        $sc.IconLocation = [string]$item.IconLocation
                    }
                    if ($null -ne $item.PSObject.Properties['Description'] -and $null -ne $item.Description) {
                        $sc.Description = [string]$item.Description
                    }
                    $sc.Save()
                    Write-Host "  已恢复原版快捷方式: $($item.FullName)" -ForegroundColor Green
                } catch {}
            }
        }
    }
    Remove-Item -LiteralPath $BackupPath -Force -ErrorAction SilentlyContinue
    try { [ShellNotifyRestore]::SHChangeNotify(0x08000000, 0, [IntPtr]::Zero, [IntPtr]::Zero) } catch {}
}
