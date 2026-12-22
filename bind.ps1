$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$msgBinding = [regex]::Unescape('\u6b63\u5728\u66f4\u65b0\u5e76\u7ed1\u5b9a\u5230\u4f60\u539f\u6709\u7684 Antigravity \u56fe\u6807\uff08\u684c\u9762 / \u5f00\u59cb\u83dc\u5355 / \u4efb\u52a1\u680f\uff09...')
Write-Host ''
Write-Host $msgBinding -ForegroundColor Cyan

$tempRoot = Join-Path $env:TEMP ('YukinoBind_' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Path $tempRoot -Force | Out-Null

$zipFile = Join-Path $tempRoot 'Yukino-Antigravity-Windows-Launcher.zip'
$extractDir = Join-Path $tempRoot 'extracted'
$zipUrl = 'https://raw.githubusercontent.com/yuezun0504/yukino-antigravity-launcher/release/Yukino-Antigravity-Windows-Launcher.zip'

try {
    Invoke-WebRequest -Uri $zipUrl -OutFile $zipFile -UseBasicParsing
    Unblock-File -Path $zipFile -ErrorAction SilentlyContinue
    Expand-Archive -Path $zipFile -DestinationPath $extractDir -Force
    Get-ChildItem -Path $extractDir -Recurse -File | Unblock-File -ErrorAction SilentlyContinue

    $installer = Join-Path $extractDir 'Yukino-Antigravity-Windows-Launcher\Install-Launcher.ps1'
    if (-not (Test-Path -LiteralPath $installer)) {
        $found = Get-ChildItem -Path $extractDir -Filter 'Install-Launcher.ps1' -Recurse | Select-Object -First 1
        if ($found) { $installer = $found.FullName }
    }

    & powershell.exe -NoProfile -ExecutionPolicy Bypass -File $installer -BindOriginal
} finally {
    Start-Sleep -Milliseconds 600
    Remove-Item -LiteralPath $tempRoot -Recurse -Force -ErrorAction SilentlyContinue
}
