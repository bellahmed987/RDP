$ErrorActionPreference = 'Stop'

$root = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$wifiConfigs = @(Get-NetIPConfiguration -ErrorAction Stop |
    Where-Object {
        $_.NetAdapter.Status -eq 'Up' -and
        $_.InterfaceAlias -match 'Wi-?Fi|Wireless' -and
        $_.IPv4DefaultGateway
    })

$wifiConfig = $wifiConfigs | Select-Object -First 1

if (-not $wifiConfig) {
    throw 'No connected Wi-Fi network with an IPv4 gateway was found. Connect this PC to Wi-Fi and run this script again.'
}

$wifiAddress = $wifiConfig.IPv4Address |
    Where-Object { $_.IPAddress -notlike '169.254.*' } |
    Select-Object -First 1 -ExpandProperty IPAddress

if (-not $wifiAddress) {
    throw "Could not find an IPv4 address for Wi-Fi interface '$($wifiConfig.InterfaceAlias)'."
}

$backendUrl = "http://${wifiAddress}:8080/actuator/health"
try {
    $health = Invoke-RestMethod -Uri $backendUrl -TimeoutSec 5
} catch {
    Write-Host 'Backend is stopped. Starting it in a background window...' -ForegroundColor Yellow
    $logDir = Join-Path $root 'logs'
    New-Item -ItemType Directory -Path $logDir -Force | Out-Null
    $stdout = Join-Path $logDir 'backend-start.log'
    $stderr = Join-Path $logDir 'backend-start-error.log'
    $backendScript = Join-Path $PSScriptRoot 'start-backend.ps1'
    $pwsh = (Get-Process -Id $PID).Path
    Start-Process -FilePath $pwsh `
        -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$backendScript`"") `
        -WorkingDirectory $root -WindowStyle Hidden `
        -RedirectStandardOutput $stdout -RedirectStandardError $stderr | Out-Null

    $deadline = (Get-Date).AddMinutes(3)
    do {
        Start-Sleep -Seconds 3
        try {
            $health = Invoke-RestMethod -Uri $backendUrl -TimeoutSec 5
            break
        } catch {
            $health = $null
        }
    } while ((Get-Date) -lt $deadline)

    if (-not $health) {
        $logTail = if (Test-Path $stderr) { (Get-Content $stderr -Tail 12) -join [Environment]::NewLine } else { '' }
        throw "Backend did not start. Check MariaDB, then inspect $stdout and $stderr. $logTail"
    }
}

if ($health.status -ne 'UP') {
    throw "Backend health at $backendUrl is '$($health.status)', not UP."
}

try {
    $rule = Get-NetFirewallRule -DisplayName 'ShareKind backend 8080' -ErrorAction SilentlyContinue |
        Where-Object { $_.Enabled -eq 'True' -and $_.Direction -eq 'Inbound' }
    if (-not $rule) {
        New-NetFirewallRule -DisplayName 'ShareKind backend 8080' -Direction Inbound `
            -Protocol TCP -LocalPort 8080 -Action Allow -Profile Private -ErrorAction Stop | Out-Null
    }
} catch {
    Write-Warning 'Could not add the Windows Firewall rule automatically. Open PowerShell as Administrator and run: New-NetFirewallRule -DisplayName "ShareKind backend 8080" -Direction Inbound -Protocol TCP -LocalPort 8080 -Action Allow -Profile Private'
}

$env:API_BASE_URL = "http://${wifiAddress}:8080/api"
Write-Host "Building the phone APK for Wi-Fi address $wifiAddress..." -ForegroundColor Cyan
& (Join-Path $PSScriptRoot 'build-release.ps1')

$apkPath = Join-Path $root 'mobile\build\app\outputs\flutter-apk\app-release.apk'
if (-not (Test-Path $apkPath)) {
    throw 'Build completed without producing the expected release APK.'
}

Write-Host ''
Write-Host "APK ready: $apkPath" -ForegroundColor Green
Write-Host "Backend URL in this APK: $($env:API_BASE_URL)" -ForegroundColor Green
Write-Host 'Install this APK on your phone. Keep the phone and PC on the same Wi-Fi and leave the backend running.' -ForegroundColor Yellow
Write-Host "Backend logs: $(Join-Path $root 'logs\backend-start.log')" -ForegroundColor DarkGray
