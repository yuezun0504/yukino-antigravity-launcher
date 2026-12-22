#Requires -Version 5.1
<#
.SYNOPSIS
    Installs the Yukinoshita Yukino x Google Antigravity Windows Launcher.
    Copies all files to %LOCALAPPDATA%\YukinoAntigravityLauncher and creates
    Desktop & Start Menu shortcuts without modifying Antigravity itself.
#>
param(
    [switch]$AutoPreview,
    [switch]$BindOriginal
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$Host.UI.RawUI.WindowTitle = '雪之下雪乃 × Antigravity 启动器安装程序'

Add-Type -AssemblyName System.Windows.Forms | Out-Null

$SourceDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$InstallDir = Join-Path $env:LOCALAPPDATA 'YukinoAntigravityLauncher'
$ShortcutName = 'Antigravity · 雪之下雪乃.lnk'

function Find-AntigravityExe {
    $existingCfgPath = Join-Path $InstallDir 'config.json'
    if (Test-Path -LiteralPath $existingCfgPath) {
        try {
            $prev = Get-Content -LiteralPath $existingCfgPath -Raw -Encoding UTF8 | ConvertFrom-Json
            if ($prev.antigravityExe -and (Test-Path -LiteralPath $prev.antigravityExe)) {
                return [string]$prev.antigravityExe
            }
        } catch {}
    }

    $candidates = @(
        (Join-Path $env:LOCALAPPDATA 'Programs\Antigravity\Antigravity.exe'),
        (Join-Path $env:LOCALAPPDATA 'Programs\antigravity\Antigravity.exe'),
        (Join-Path $env:LOCALAPPDATA 'Programs\Google Antigravity\Antigravity.exe'),
        (Join-Path $env:LOCALAPPDATA 'Antigravity\Antigravity.exe'),
        (Join-Path $env:ProgramFiles 'Antigravity\Antigravity.exe'),
        (Join-Path $env:ProgramFiles 'Google\Antigravity\Antigravity.exe'),
        (Join-Path ${env:ProgramFiles(x86)} 'Antigravity\Antigravity.exe')
    )
    foreach ($p in $candidates) {
        if (-not [string]::IsNullOrWhiteSpace($p) -and (Test-Path -LiteralPath $p)) {
            return $p
        }
    }

    $wsh = New-Object -ComObject WScript.Shell
    $menuDirs = @(
        (Join-Path $env:APPDATA 'Microsoft\Windows\Start Menu\Programs'),
        (Join-Path $env:ProgramData 'Microsoft\Windows\Start Menu\Programs')
    )
    foreach ($dir in $menuDirs) {
        if (-not (Test-Path -LiteralPath $dir)) { continue }
        $lnks = Get-ChildItem -LiteralPath $dir -Filter '*Antigravity*.lnk' -Recurse -ErrorAction SilentlyContinue
        foreach ($lnk in $lnks) {
            try {
                $target = $wsh.CreateShortcut($lnk.FullName).TargetPath
                if ($target -and $target -match 'Antigravity\.exe$' -and (Test-Path -LiteralPath $target)) {
                    return $target
                }
            } catch {}
        }
    }

    $regRoots = @(
        'HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
    )
    foreach ($root in $regRoots) {
        $items = Get-ItemProperty -Path $root -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -like '*Antigravity*' }
        foreach ($item in $items) {
            if ($item.InstallLocation) {
                $exe = Join-Path $item.InstallLocation 'Antigravity.exe'
                if (Test-Path -LiteralPath $exe) { return $exe }
            }
            if ($item.DisplayIcon) {
                $iconPath = ($item.DisplayIcon -split ',')[0].Trim('"')
                if ($iconPath -match 'Antigravity\.exe$' -and (Test-Path -LiteralPath $iconPath)) {
                    return $iconPath
                }
            }
        }
    }
    return $null
}

Write-Host ''
Write-Host '============================================================' -ForegroundColor Cyan
Write-Host '   雪之下雪乃 × Google Antigravity Windows 专属启动器安装   ' -ForegroundColor White
Write-Host '============================================================' -ForegroundColor Cyan
Write-Host ''
Write-Host '[1/4] 正在查找本机 Antigravity App 安装路径...' -ForegroundColor Gray

$agExe = Find-AntigravityExe
if ($agExe) {
    Write-Host "  已自动定位: $agExe" -ForegroundColor Green
} else {
    Write-Host '  未在默认目录找到 Antigravity.exe，请在弹出窗口中手动选择。' -ForegroundColor Yellow
    $dlg = New-Object System.Windows.Forms.OpenFileDialog
    $dlg.Title = '请选择 Antigravity.exe 所在位置'
    $dlg.Filter = 'Antigravity 主程序 (Antigravity.exe)|Antigravity.exe|所有可执行文件 (*.exe)|*.exe'
    $dlg.InitialDirectory = Join-Path $env:LOCALAPPDATA 'Programs'
    if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
        $agExe = $dlg.FileName
        Write-Host "  已选择: $agExe" -ForegroundColor Green
    } else {
        Write-Host '  未选择路径，稍后仍可在 config.json 中手动填写 antigravityExe。' -ForegroundColor Yellow
        $agExe = ''
    }
}

Write-Host ''
Write-Host "[2/4] 正在部署启动器文件至 $InstallDir ..." -ForegroundColor Gray
New-Item -ItemType Directory -Path $InstallDir -Force | Out-Null

$filesToCopy = @(
    'yukino-splash.html',
    'yukino-antigravity.ico',
    'launch.vbs',
    'Launch-YukinoAntigravity.ps1',
    'Bind-OriginalShortcuts.ps1',
    'Restore-OriginalShortcuts.ps1',
    'Uninstall-Launcher.ps1',
    '接管原版Antigravity图标.bat',
    '恢复原版Antigravity图标.bat',
    '卸载启动器.bat',
    'README.txt'
)
foreach ($f in $filesToCopy) {
    $src = Join-Path $SourceDir $f
    if (Test-Path -LiteralPath $src) {
        Copy-Item -LiteralPath $src -Destination (Join-Path $InstallDir $f) -Force
    }
}

# Write or update config.json (preserving existing user preferences while adding new defaults)
$destCfgPath = Join-Path $InstallDir 'config.json'
$srcCfgPath = Join-Path $SourceDir 'config.json'
$defaultCfg = Get-Content -LiteralPath $srcCfgPath -Raw -Encoding UTF8 | ConvertFrom-Json
if (Test-Path -LiteralPath $destCfgPath) {
    $existingCfg = Get-Content -LiteralPath $destCfgPath -Raw -Encoding UTF8 | ConvertFrom-Json
    foreach ($prop in $defaultCfg.PSObject.Properties.Name) {
        if ($null -ne $existingCfg.PSObject.Properties[$prop]) {
            $defaultCfg.$prop = $existingCfg.$prop
        }
    }
}
$cfgObj = $defaultCfg
if (-not [string]::IsNullOrWhiteSpace($agExe)) {
    $cfgObj.antigravityExe = $agExe
}
$jsonOut = $cfgObj | ConvertTo-Json -Depth 5
[System.IO.File]::WriteAllText($destCfgPath, $jsonOut, (New-Object System.Text.UTF8Encoding($false)))

Write-Host ''
Write-Host '[3/4] 正在配置快捷方式...' -ForegroundColor Gray
$wsh = New-Object -ComObject WScript.Shell
$wscriptPath = Join-Path $env:SystemRoot 'System32\wscript.exe'
$vbsTarget = Join-Path $InstallDir 'launch.vbs'
$iconFile = Join-Path $InstallDir 'yukino-antigravity.ico'

if ($BindOriginal) {
    $bindScript = Join-Path $InstallDir 'Bind-OriginalShortcuts.ps1'
    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $bindScript
} else {
    $shortcutLocations = @(
        (Join-Path ([Environment]::GetFolderPath('Desktop')) $ShortcutName),
        (Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs\$ShortcutName")
    )

    foreach ($lnkPath in $shortcutLocations) {
        $sc = $wsh.CreateShortcut($lnkPath)
        $sc.TargetPath = $wscriptPath
        $sc.Arguments = "//B //NoLogo `"$vbsTarget`""
        $sc.WorkingDirectory = $InstallDir
        $sc.IconLocation = "$iconFile,0"
        $sc.Description = '雪之下雪乃 × Google Antigravity 专属启动器'
        $sc.Save()
        Write-Host "  已创建: $lnkPath" -ForegroundColor Green
    }
}

Write-Host ''
Write-Host '[4/4] 安装完成！' -ForegroundColor Cyan
if ($BindOriginal) {
    Write-Host '  • 已直接绑定到你原有的 Antigravity 图标（桌面 / 开始菜单 / 任务栏）。' -ForegroundColor White
    Write-Host '  • 以后照常点原来的 Antigravity 图标即可全屏播放雪乃动画（最小化切回不重播）。' -ForegroundColor White
} else {
    Write-Host '  • 桌面和开始菜单已生成「Antigravity · 雪之下雪乃」图标。' -ForegroundColor White
    Write-Host '  • 如想直接点原版 Antigravity 图标生效，可双击目录内的「接管原版Antigravity图标.bat」。' -ForegroundColor White
}
Write-Host "  • 自定义配置请编辑: $destCfgPath" -ForegroundColor Gray
Write-Host ''

if ($AutoPreview) {
    Write-Host '正在为你全屏播放雪之下雪乃启动动画预览...' -ForegroundColor Cyan
    $psLauncher = Join-Path $InstallDir 'Launch-YukinoAntigravity.ps1'
    Start-Process -FilePath 'powershell.exe' -WindowStyle Hidden -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$psLauncher`" -ForceSplash"
} elseif (-not $BindOriginal) {
    $ans = Read-Host '是否立即预览一次全屏启动动画？(Y/N，默认 Y)'
    if ([string]::IsNullOrWhiteSpace($ans) -or $ans -match '^[Yy]') {
        $psLauncher = Join-Path $InstallDir 'Launch-YukinoAntigravity.ps1'
        Start-Process -FilePath 'powershell.exe' -WindowStyle Hidden -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$psLauncher`" -ForceSplash"
    }
}
