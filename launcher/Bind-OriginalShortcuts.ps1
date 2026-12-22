#Requires -Version 5.1
<#
.SYNOPSIS
    Binds existing official "Antigravity" shortcuts (Desktop, Start Menu, and
    Taskbar pinned) to the Yukino silent launcher while keeping the official
    Antigravity icon, and backs up original shortcut targets for 1-click restore.
#>
param(
    [switch]$KeepYukinoShortcut
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
public static class ShellNotify {
    [DllImport("shell32.dll")]
    public static extern void SHChangeNotify(int wEventId, uint uFlags, IntPtr dwItem1, IntPtr dwItem2);
}
"@ -ErrorAction SilentlyContinue | Out-Null

$InstallDir = Join-Path $env:LOCALAPPDATA 'YukinoAntigravityLauncher'
$ConfigPath = Join-Path $InstallDir 'config.json'
$BackupPath = Join-Path $InstallDir 'shortcut-backups.json'
$VbsTarget  = Join-Path $InstallDir 'launch.vbs'
$WscriptExe = Join-Path $env:SystemRoot 'System32\wscript.exe'

if (-not (Test-Path -LiteralPath $VbsTarget)) {
    Write-Host '尚未安装启动器核心文件，请先运行一键安装脚本。' -ForegroundColor Red
    exit 1
}

$agExe = ''
if (Test-Path -LiteralPath $ConfigPath) {
    try {
        $cfg = Get-Content -LiteralPath $ConfigPath -Raw -Encoding UTF8 | ConvertFrom-Json
        $agExe = [string]$cfg.antigravityExe
    } catch {}
}
if ([string]::IsNullOrWhiteSpace($agExe) -or -not (Test-Path -LiteralPath $agExe)) {
    $fallback = Join-Path $env:LOCALAPPDATA 'Programs\Antigravity\Antigravity.exe'
    if (Test-Path -LiteralPath $fallback) { $agExe = $fallback }
}

$wsh = New-Object -ComObject WScript.Shell

# Load existing backup map so repeated runs never overwrite true original targets
$backups = @{}
if (Test-Path -LiteralPath $BackupPath) {
    try {
        $rawJson = Get-Content -LiteralPath $BackupPath -Raw -Encoding UTF8
        if (-not [string]::IsNullOrWhiteSpace($rawJson)) {
            $arr = @($rawJson | ConvertFrom-Json)
            foreach ($item in $arr) {
                if ($null -ne $item -and $item.PSObject.Properties['FullName'] -and $item.FullName) {
                    $backups[$item.FullName] = $item
                }
            }
        }
    } catch {}
}

$searchRoots = @(
    ([Environment]::GetFolderPath('Desktop')),
    (Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs'),
    (Join-Path $env:APPDATA 'Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar'),
    ([Environment]::GetFolderPath('CommonDesktopDirectory')),
    (Join-Path $env:ProgramData 'Microsoft\Windows\Start Menu\Programs')
)

$boundCount = 0
foreach ($root in $searchRoots) {
    if ([string]::IsNullOrWhiteSpace($root) -or -not (Test-Path -LiteralPath $root)) { continue }
    $lnks = Get-ChildItem -LiteralPath $root -Filter '*.lnk' -Recurse -ErrorAction SilentlyContinue
    foreach ($lnk in $lnks) {
        if ($lnk.Name -like '*雪之下雪乃*') { continue }
        try {
            $sc = $wsh.CreateShortcut($lnk.FullName)
            $target = [string]$sc.TargetPath
            $args = [string]$sc.Arguments

            $isOfficialAg = $false
            if (-not [string]::IsNullOrWhiteSpace($agExe) -and ($target -ieq $agExe)) {
                $isOfficialAg = $true
            } elseif ($target -match '(?i)\\Antigravity\.exe$') {
                $isOfficialAg = $true
            } elseif (($target -match '(?i)wscript\.exe$') -and ($args -like "*$VbsTarget*")) {
                $isOfficialAg = $true
            }

            if (-not $isOfficialAg) { continue }

            # Save original metadata before first takeover
            if (-not $backups.ContainsKey($lnk.FullName) -and -not ($target -match '(?i)wscript\.exe$')) {
                $backups[$lnk.FullName] = [PSCustomObject]@{
                    FullName         = $lnk.FullName
                    TargetPath       = $target
                    Arguments        = $args
                    WorkingDirectory = [string]$sc.WorkingDirectory
                    IconLocation     = [string]$sc.IconLocation
                    Description      = [string]$sc.Description
                }
            }

            # Persist resolved Antigravity.exe into config.json if needed
            if ([string]::IsNullOrWhiteSpace($agExe) -and ($target -match '(?i)\\Antigravity\.exe$')) {
                $agExe = $target
            }

            $iconToUse = if (-not [string]::IsNullOrWhiteSpace($agExe)) { "$agExe,0" } else { [string]$sc.IconLocation }

            $sc.TargetPath       = $WscriptExe
            $sc.Arguments        = "//B //NoLogo `"$VbsTarget`""
            $sc.WorkingDirectory = $InstallDir
            if (-not [string]::IsNullOrWhiteSpace($iconToUse)) {
                $sc.IconLocation = $iconToUse
            }
            $sc.Save()
            $boundCount++
            Write-Host "  已接管原版图标: $($lnk.FullName)" -ForegroundColor Green
        } catch {
            Write-Host "  跳过系统只读快捷方式(需管理员权限): $($lnk.FullName)" -ForegroundColor DarkYellow
        }
    }
}

# Save backup manifest
if ($backups.Count -gt 0) {
    $backupList = @($backups.Values)
    $backupJson = ConvertTo-Json -InputObject $backupList -Depth 5
    [System.IO.File]::WriteAllText($BackupPath, $backupJson, (New-Object System.Text.UTF8Encoding($false)))
}

# Remove redundant extra Yukino desktop shortcut unless user wants both
if (-not $KeepYukinoShortcut -and $boundCount -gt 0) {
    $extraDesktop = Join-Path ([Environment]::GetFolderPath('Desktop')) 'Antigravity · 雪之下雪乃.lnk'
    if (Test-Path -LiteralPath $extraDesktop) {
        Remove-Item -LiteralPath $extraDesktop -Force -ErrorAction SilentlyContinue
        Write-Host '  已自动合并并清理桌面上多余的第二个图标，保持桌面整洁。' -ForegroundColor Gray
    }
}

# Refresh Windows Explorer & Taskbar shortcut cache immediately
try { [ShellNotify]::SHChangeNotify(0x08000000, 0, [IntPtr]::Zero, [IntPtr]::Zero) } catch {}

Write-Host ''
if ($boundCount -gt 0) {
    Write-Host "已完成！共接管 $boundCount 个原版 Antigravity 图标（桌面 / 开始菜单 / 任务栏）。" -ForegroundColor Cyan
    Write-Host '现在你直接点击原本的 Antigravity 图标，就会全屏播放雪乃启动动画（已运行时点击则直接切回不重播）。' -ForegroundColor White
} else {
    Write-Host '未扫描到原版 Antigravity 快捷方式，已保留「Antigravity · 雪之下雪乃」快捷方式供你使用。' -ForegroundColor Yellow
}
