$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$msgDownloading = [regex]::Unescape('\u6b63\u5728\u4e0b\u8f7d\u300c\u96ea\u4e4b\u4e0b\u96ea\u4e43 \u00d7 Antigravity\u300dWindows \u542f\u52a8\u5668\u5b89\u88c5\u5305...')
$msgExtracting  = [regex]::Unescape('\u4e0b\u8f7d\u5b8c\u6210\uff0c\u6b63\u5728\u89e3\u538b\u5e76\u914d\u7f6e\u684c\u9762\u5feb\u6377\u65b9\u5f0f...')

Write-Host ''
Write-Host $msgDownloading -ForegroundColor Cyan

$tempRoot = Join-Path $env:TEMP ('YukinoAG_' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Path $tempRoot -Force | Out-Null

$zipFile = Join-Path $tempRoot 'Yukino-Antigravity-Windows-Launcher.zip'
$extractDir = Join-Path $tempRoot 'extracted'
$zipUrl = 'https://raw.githubusercontent.com/yuezun0504/yukino-antigravity-launcher/release/Yukino-Antigravity-Windows-Launcher.zip'

try {
    Invoke-WebRequest -Uri $zipUrl -OutFile $zipFile -UseBasicParsing
    Unblock-File -Path $zipFile -ErrorAction SilentlyContinue

    Write-Host $msgExtracting -ForegroundColor Gray
    Expand-Archive -Path $zipFile -DestinationPath $extractDir -Force
    Get-ChildItem -Path $extractDir -Recurse -File | Unblock-File -ErrorAction SilentlyContinue

    $installer = Join-Path $extractDir 'Yukino-Antigravity-Windows-Launcher\Install-Launcher.ps1'
    if (-not (Test-Path -LiteralPath $installer)) {
        $found = Get-ChildItem -Path $extractDir -Filter 'Install-Launcher.ps1' -Recurse | Select-Object -First 1
        if ($found) { $installer = $found.FullName }
    }

    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $installer -AutoPreview
} finally {
    Start-Sleep -Milliseconds 800
    Remove-Item -LiteralPath $tempRoot -Recurse -Force -ErrorAction SilentlyContinue
}
