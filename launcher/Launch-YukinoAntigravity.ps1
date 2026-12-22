#Requires -Version 5.1
<#
.SYNOPSIS
    Yukinoshita Yukino x Google Antigravity Windows Silent Splash Launcher.
    - Cold start: plays borderless fullscreen Yukino animation while warming up
      Antigravity App behind the curtain, then hands focus seamlessly to Antigravity.
    - Already running / minimized: restores & focuses the existing Antigravity window
      immediately WITHOUT replaying the startup animation.
#>
param(
    [switch]$ForceSplash
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'SilentlyContinue'

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$ConfigPath = Join-Path $ScriptDir 'config.json'
$HtmlPath = Join-Path $ScriptDir 'yukino-splash.html'
$ProfileDir = Join-Path $ScriptDir 'EdgeProfile'

# Single-instance guard so rapid double-clicks do not spawn overlapping splashes
$createdNew = $false
$mutex = New-Object System.Threading.Mutex($false, 'Local\YukinoAntigravitySplashMutex', [ref]$createdNew)
if (-not $createdNew) {
    exit 0
}

Add-Type -AssemblyName System.Windows.Forms | Out-Null

Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
using System.Text;

public static class YukinoWin32 {
    public delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);

    [StructLayout(LayoutKind.Sequential)]
    public struct RECT {
        public int Left;
        public int Top;
        public int Right;
        public int Bottom;
    }

    [DllImport("user32.dll")]
    public static extern bool EnumWindows(EnumWindowsProc lpEnumFunc, IntPtr lParam);

    [DllImport("user32.dll")]
    public static extern bool IsWindowVisible(IntPtr hWnd);

    [DllImport("user32.dll")]
    public static extern bool GetWindowRect(IntPtr hWnd, out RECT lpRect);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    public static extern int GetWindowText(IntPtr hWnd, StringBuilder lpString, int nMaxCount);

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    public static extern int GetWindowTextLength(IntPtr hWnd);

    [DllImport("user32.dll")]
    public static extern bool SetWindowPos(IntPtr hWnd, IntPtr hWndInsertAfter, int X, int Y, int cx, int cy, uint uFlags);

    [DllImport("user32.dll")]
    public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);

    [DllImport("user32.dll")]
    public static extern bool IsIconic(IntPtr hWnd);

    [DllImport("user32.dll")]
    public static extern bool SetForegroundWindow(IntPtr hWnd);

    [DllImport("user32.dll")]
    public static extern IntPtr GetForegroundWindow();

    [DllImport("user32.dll")]
    public static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint lpdwProcessId);

    [DllImport("kernel32.dll")]
    public static extern uint GetCurrentThreadId();

    [DllImport("user32.dll")]
    public static extern bool AttachThreadInput(uint idAttach, uint idAttachTo, bool fAttach);

    [DllImport("user32.dll")]
    public static extern bool PostMessage(IntPtr hWnd, uint Msg, IntPtr wParam, IntPtr lParam);

    public static readonly IntPtr HWND_TOPMOST = new IntPtr(-1);
    public static readonly IntPtr HWND_NOTOPMOST = new IntPtr(-2);
    public const uint SWP_NOSIZE = 0x0001;
    public const uint SWP_NOMOVE = 0x0002;
    public const uint SWP_SHOWWINDOW = 0x0040;
    public const int SW_RESTORE = 9;
    public const uint WM_CLOSE = 0x0010;
    public const uint WM_KEYDOWN = 0x0100;
    public const uint WM_KEYUP = 0x0101;
    public const int VK_F11 = 0x7A;

    public static IntPtr FindWindowByTitleContains(string needle) {
        IntPtr found = IntPtr.Zero;
        EnumWindows((hWnd, lParam) => {
            if (!IsWindowVisible(hWnd)) return true;
            int len = GetWindowTextLength(hWnd);
            if (len <= 0) return true;
            var sb = new StringBuilder(len + 1);
            GetWindowText(hWnd, sb, sb.Capacity);
            string title = sb.ToString();
            if (title.IndexOf(needle, StringComparison.OrdinalIgnoreCase) >= 0) {
                found = hWnd;
                return false;
            }
            return true;
        }, IntPtr.Zero);
        return found;
    }

    public static void ForceForeground(IntPtr hWnd) {
        if (hWnd == IntPtr.Zero) return;
        if (IsIconic(hWnd)) {
            ShowWindow(hWnd, SW_RESTORE);
        }
        IntPtr fg = GetForegroundWindow();
        uint fgPid;
        uint fgThread = GetWindowThreadProcessId(fg, out fgPid);
        uint curThread = GetCurrentThreadId();
        bool attached = false;
        if (fgThread != 0 && fgThread != curThread) {
            attached = AttachThreadInput(curThread, fgThread, true);
        }
        SetForegroundWindow(hWnd);
        if (attached) {
            AttachThreadInput(curThread, fgThread, false);
        }
    }

    public static bool IsCoveringMonitor(IntPtr hWnd, int screenW, int screenH) {
        RECT r;
        if (!GetWindowRect(hWnd, out r)) return false;
        int w = r.Right - r.Left;
        int h = r.Bottom - r.Top;
        return (w >= screenW - 4 && h >= screenH - 4);
    }

    public static void SendF11(IntPtr hWnd) {
        if (hWnd == IntPtr.Zero) return;
        PostMessage(hWnd, WM_KEYDOWN, new IntPtr(VK_F11), IntPtr.Zero);
        PostMessage(hWnd, WM_KEYUP, new IntPtr(VK_F11), IntPtr.Zero);
    }
}
"@ | Out-Null

function Get-LauncherConfig {
    $defaults = [PSCustomObject]@{
        antigravityExe        = ''
        displayMode           = 'fullscreen'
        skipSplashWhenRunning = $true
        scene                 = 'dark'
        quote                 = 'random'
        audio                 = $true
        autoCloseMs           = 1800
        warmupDelayMs         = 900
        windowWidth           = 1152
        windowHeight          = 648
    }
    if (Test-Path -LiteralPath $ConfigPath) {
        try {
            $parsed = Get-Content -LiteralPath $ConfigPath -Raw -Encoding UTF8 | ConvertFrom-Json
            foreach ($prop in $defaults.PSObject.Properties.Name) {
                if ($null -ne $parsed.PSObject.Properties[$prop]) {
                    $defaults.$prop = $parsed.$prop
                }
            }
        } catch {}
    }
    return $defaults
}

function Resolve-AntigravityExe([string]$ConfiguredPath) {
    if (-not [string]::IsNullOrWhiteSpace($ConfiguredPath) -and (Test-Path -LiteralPath $ConfiguredPath)) {
        return $ConfiguredPath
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

function Get-TargetProcessName([string]$ExePath) {
    if (-not [string]::IsNullOrWhiteSpace($ExePath)) {
        return [System.IO.Path]::GetFileNameWithoutExtension($ExePath)
    }
    return 'Antigravity'
}

function Get-RunningAntigravityMainHandle([string]$ExePath) {
    $targetName = Get-TargetProcessName $ExePath
    $procs = Get-Process -Name $targetName -ErrorAction SilentlyContinue
    foreach ($proc in $procs) {
        if ($proc.MainWindowHandle -ne [IntPtr]::Zero) {
            return $proc.MainWindowHandle
        }
    }
    return [IntPtr]::Zero
}

function Test-AntigravityMainProcessRunning([string]$ExePath) {
    $targetName = Get-TargetProcessName $ExePath
    $procs = Get-Process -Name $targetName -ErrorAction SilentlyContinue
    if (-not $procs) { return $false }

    # Visible or minimized top-level window exists
    foreach ($proc in $procs) {
        if ($proc.MainWindowHandle -ne [IntPtr]::Zero) {
            return $true
        }
    }

    # Tray / background mode: detect main Electron process (without --type= helper flag)
    try {
        $exeFile = "$targetName.exe"
        $cimProcs = Get-CimInstance Win32_Process -Filter "Name='$exeFile'" -ErrorAction SilentlyContinue
        foreach ($cp in $cimProcs) {
            $cmd = [string]$cp.CommandLine
            if (-not ($cmd -match '--type=')) {
                return $true
            }
        }
    } catch {
        # Fallback: if CIM fails, treat existing process list as running
        return ($procs.Count -gt 0)
    }
    return $false
}

function Resolve-BrowserExe {
    $candidates = @(
        (Join-Path ${env:ProgramFiles(x86)} 'Microsoft\Edge\Application\msedge.exe'),
        (Join-Path $env:ProgramFiles 'Microsoft\Edge\Application\msedge.exe'),
        (Join-Path $env:LOCALAPPDATA 'Microsoft\Edge\Application\msedge.exe'),
        (Join-Path $env:ProgramFiles 'Google\Chrome\Application\chrome.exe'),
        (Join-Path ${env:ProgramFiles(x86)} 'Google\Chrome\Application\chrome.exe'),
        (Join-Path $env:LOCALAPPDATA 'Google\Chrome\Application\chrome.exe')
    )
    foreach ($p in $candidates) {
        if (-not [string]::IsNullOrWhiteSpace($p) -and (Test-Path -LiteralPath $p)) {
            return $p
        }
    }
    return $null
}

function Focus-AntigravityWindow([string]$ExePath) {
    for ($attempt = 0; $attempt -lt 28; $attempt++) {
        $hwnd = Get-RunningAntigravityMainHandle $ExePath
        if ($hwnd -ne [IntPtr]::Zero) {
            [YukinoWin32]::ForceForeground($hwnd)
            return $true
        }
        Start-Sleep -Milliseconds 120
    }
    return $false
}

function Close-SplashEdgeProcesses([IntPtr]$SplashHwnd) {
    if ($SplashHwnd -ne [IntPtr]::Zero) {
        [YukinoWin32]::SetWindowPos($SplashHwnd, [YukinoWin32]::HWND_NOTOPMOST, 0, 0, 0, 0, [YukinoWin32]::SWP_NOMOVE -bor [YukinoWin32]::SWP_NOSIZE) | Out-Null
        [YukinoWin32]::PostMessage($SplashHwnd, [YukinoWin32]::WM_CLOSE, [IntPtr]::Zero, [IntPtr]::Zero) | Out-Null
        Start-Sleep -Milliseconds 250
    }
    try {
        $escapedProfile = $ProfileDir.ToLowerInvariant()
        $procs = Get-CimInstance Win32_Process -Filter "Name='msedge.exe' OR Name='chrome.exe'" -ErrorAction SilentlyContinue
        foreach ($p in $procs) {
            if ($p.CommandLine -and $p.CommandLine.ToLowerInvariant().Contains($escapedProfile)) {
                Stop-Process -Id $p.ProcessId -Force -ErrorAction SilentlyContinue
            }
        }
    } catch {}
}

$listener = $null
$splashHwnd = [IntPtr]::Zero
$antigravityStarted = $false

try {
    $cfg = Get-LauncherConfig
    $agExe = Resolve-AntigravityExe $cfg.antigravityExe

    # If Antigravity is already running (minimized, occluded, or in system tray),
    # restore and focus it directly without replaying the startup animation.
    if (-not $ForceSplash -and $cfg.skipSplashWhenRunning -and (Test-AntigravityMainProcessRunning $agExe)) {
        $existingHwnd = Get-RunningAntigravityMainHandle $agExe
        if ($existingHwnd -ne [IntPtr]::Zero) {
            [YukinoWin32]::ForceForeground($existingHwnd)
        } elseif ($agExe) {
            # Hidden in system tray: trigger Electron single-instance wake-up
            Start-Process -FilePath $agExe
            Focus-AntigravityWindow $agExe | Out-Null
        }
        exit 0
    }

    $browserExe = Resolve-BrowserExe

    if (-not $browserExe -or -not (Test-Path -LiteralPath $HtmlPath)) {
        if ($agExe) { Start-Process -FilePath $agExe }
        exit 0
    }

    if (-not (Test-Path -LiteralPath $ProfileDir)) {
        New-Item -ItemType Directory -Path $ProfileDir -Force | Out-Null
    }

    $htmlBytes = [System.IO.File]::ReadAllBytes($HtmlPath)

    # Admin-free loopback TcpListener on OS-assigned free port
    $listener = New-Object System.Net.Sockets.TcpListener([System.Net.IPAddress]::Loopback, 0)
    $listener.Start()
    $port = $listener.LocalEndpoint.Port

    $audioFlag = if ($cfg.audio) { '1' } else { '0' }
    $sceneArg = [Uri]::EscapeDataString([string]$cfg.scene)
    $quoteArg = [Uri]::EscapeDataString([string]$cfg.quote)
    $autoCloseArg = [int]$cfg.autoCloseMs
    $splashUrl = "http://127.0.0.1:$port/?launcher=1&scene=$sceneArg&quote=$quoteArg&audio=$audioFlag&autoCloseMs=$autoCloseArg"

    $browserArgs = New-Object System.Collections.Generic.List[string]
    $browserArgs.Add("--user-data-dir=`"$ProfileDir`"")
    $browserArgs.Add("--app=`"$splashUrl`"")
    $browserArgs.Add('--autoplay-policy=no-user-gesture-required')
    $browserArgs.Add('--no-first-run')
    $browserArgs.Add('--no-default-browser-check')
    $browserArgs.Add('--disable-session-crashed-bubble')
    $browserArgs.Add('--disable-infobars')
    $browserArgs.Add('--disable-features=msEdgeSidebarV2,EdgeCollections')

    $wantFullscreen = ($cfg.displayMode -ne 'windowed')
    $primaryBounds = [System.Windows.Forms.Screen]::PrimaryScreen.Bounds

    if (-not $wantFullscreen) {
        $w = [Math]::Max(640, [int]$cfg.windowWidth)
        $h = [Math]::Max(360, [int]$cfg.windowHeight)
        $area = [System.Windows.Forms.Screen]::PrimaryScreen.WorkingArea
        $x = [int]($area.Left + ($area.Width - $w) / 2)
        $y = [int]($area.Top + ($area.Height - $h) / 2)
        $browserArgs.Add("--window-size=$w,$h")
        $browserArgs.Add("--window-position=$x,$y")
    } else {
        $browserArgs.Add('--start-fullscreen')
    }

    $edgeProc = Start-Process -FilePath $browserExe -ArgumentList ($browserArgs -join ' ') -PassThru
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $done = $false
    $windowSeen = $false
    $fullscreenChecked = $false
    $windowSeenAt = 0
    $warmupMs = [Math]::Max(200, [int]$cfg.warmupDelayMs)
    $maxWaitMs = 180000

    while (-not $done -and $sw.ElapsedMilliseconds -lt $maxWaitMs) {
        while ($listener.Pending()) {
            $client = $null
            try {
                $client = $listener.AcceptTcpClient()
                $client.ReceiveTimeout = 1000
                $stream = $client.GetStream()
                $reader = New-Object System.IO.StreamReader($stream, [System.Text.Encoding]::ASCII, $false, 1024, $true)
                $reqLine = $reader.ReadLine()
                while ($true) {
                    $hdr = $reader.ReadLine()
                    if ([string]::IsNullOrEmpty($hdr)) { break }
                }

                if ($reqLine -and $reqLine -match '^(GET|POST)\s+([^\s]+)') {
                    $path = $Matches[2]
                    if ($path -like '/done*') {
                        $respHdr = "HTTP/1.1 200 OK`r`nContent-Length: 2`r`nConnection: close`r`n`r`nOK"
                        $buf = [System.Text.Encoding]::ASCII.GetBytes($respHdr)
                        $stream.Write($buf, 0, $buf.Length)
                        $stream.Flush()
                        $done = $true
                    } elseif ($path -like '/favicon.ico*') {
                        $respHdr = "HTTP/1.1 204 No Content`r`nConnection: close`r`n`r`n"
                        $buf = [System.Text.Encoding]::ASCII.GetBytes($respHdr)
                        $stream.Write($buf, 0, $buf.Length)
                        $stream.Flush()
                    } else {
                        $respHdr = "HTTP/1.1 200 OK`r`nContent-Type: text/html; charset=utf-8`r`nCache-Control: no-store`r`nContent-Length: $($htmlBytes.Length)`r`nConnection: close`r`n`r`n"
                        $hdrBytes = [System.Text.Encoding]::ASCII.GetBytes($respHdr)
                        $stream.Write($hdrBytes, 0, $hdrBytes.Length)
                        $stream.Write($htmlBytes, 0, $htmlBytes.Length)
                        $stream.Flush()
                    }
                }
            } catch {} finally {
                if ($client) { try { $client.Close() } catch {} }
            }
        }

        # Pin splash window TOPMOST once visible so Antigravity warm-up never steals focus mid-animation
        if ($splashHwnd -eq [IntPtr]::Zero) {
            $h = [YukinoWin32]::FindWindowByTitleContains('Yukinoshita Yukino [Splash]')
            if ($h -ne [IntPtr]::Zero) {
                $splashHwnd = $h
                $windowSeen = $true
                $windowSeenAt = $sw.ElapsedMilliseconds
                [YukinoWin32]::SetWindowPos($splashHwnd, [YukinoWin32]::HWND_TOPMOST, 0, 0, 0, 0, [YukinoWin32]::SWP_NOMOVE -bor [YukinoWin32]::SWP_NOSIZE -bor [YukinoWin32]::SWP_SHOWWINDOW) | Out-Null
                [YukinoWin32]::ForceForeground($splashHwnd)
            }
        } else {
            # Guarantee true borderless fullscreen even on first Edge profile initialization
            if ($wantFullscreen -and -not $fullscreenChecked -and ($sw.ElapsedMilliseconds - $windowSeenAt) -ge 220) {
                $fullscreenChecked = $true
                if (-not [YukinoWin32]::IsCoveringMonitor($splashHwnd, $primaryBounds.Width, $primaryBounds.Height)) {
                    [YukinoWin32]::SendF11($splashHwnd)
                }
            }
            if (-not [YukinoWin32]::IsWindowVisible($splashHwnd)) {
                $done = $true
            }
        }

        # Warm up Antigravity App behind the splash curtain
        if (-not $antigravityStarted -and $agExe -and ($sw.ElapsedMilliseconds -ge $warmupMs) -and ($windowSeen -or $sw.ElapsedMilliseconds -ge ($warmupMs + 1500))) {
            $antigravityStarted = $true
            Start-Process -FilePath $agExe
        }

        if ($edgeProc.HasExited -and $sw.ElapsedMilliseconds -gt 2200 -and -not $windowSeen) {
            break
        }

        Start-Sleep -Milliseconds 35
    }

    if (-not $antigravityStarted -and $agExe) {
        $antigravityStarted = $true
        Start-Process -FilePath $agExe
    }

    Close-SplashEdgeProcesses $splashHwnd
    Focus-AntigravityWindow $agExe | Out-Null

} finally {
    if ($listener) { try { $listener.Stop() } catch {} }
    if ($mutex) {
        try { $mutex.ReleaseMutex() } catch {}
        try { $mutex.Dispose() } catch {}
    }
}
