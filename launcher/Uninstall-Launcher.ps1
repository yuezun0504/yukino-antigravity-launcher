#Requires -Version 5.1
<#
.SYNOPSIS
    Cleanly uninstalls the Yukinoshita Yukino x Google Antigravity Windows Launcher.
    Removes Desktop & Start Menu shortcuts and %LOCALAPPDATA%\YukinoAntigravityLauncher.
    Never modifies Google Antigravity itself.
#>

Set-StrictMode -Version Latest
$ErrorActionPreference = 'SilentlyContinue'

[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$Host.UI.RawUI.WindowTitle = '卸载 雪之下雪乃 × Antigravity 启动器'

$InstallDir = Join-Path $env:LOCALAPPDATA 'YukinoAntigravityLauncher'
$ShortcutName = 'Antigravity · 雪之下雪乃.lnk'

Write-Host ''
Write-Host '正在移除雪之下雪乃 × Antigravity 启动器...' -ForegroundColor Cyan

$restoreScript = Join-Path $InstallDir 'Restore-OriginalShortcuts.ps1'
if (Test-Path -LiteralPath $restoreScript) {
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $restoreScript
}

$shortcuts = @(
    (Join-Path ([Environment]::GetFolderPath('Desktop')) $ShortcutName),
    (Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs\$ShortcutName")
)
foreach ($lnk in $shortcuts) {
    if (Test-Path -LiteralPath $lnk) {
        Remove-Item -LiteralPath $lnk -Force
        Write-Host "  已删除快捷方式: $lnk" -ForegroundColor Green
    }
}

if (Test-Path -LiteralPath $InstallDir) {
    Remove-Item -LiteralPath $InstallDir -Recurse -Force
    Write-Host "  已清理启动器目录: $InstallDir" -ForegroundColor Green
}

Write-Host ''
Write-Host '卸载完成（原版 Antigravity 快捷方式已自动恢复，官方程序与个人数据未受任何影响）。' -ForegroundColor White
Write-Host '如之前曾固定到任务栏，右键任务栏旧图标选择「从任务栏取消固定」即可。' -ForegroundColor Gray
Write-Host ''
Read-Host '按回车键退出'
