<#
.SYNOPSIS
  One-click start for CogniCare AI: starts the emotion service (Module 2),
  waits until it is ready, then runs the Flutter app.

.EXAMPLE
  .\run_dev.ps1                  # app in Chrome (default)
  .\run_dev.ps1 -Device android  # Android emulator
  .\run_dev.ps1 -Device phone    # real phone on the same Wi-Fi
  .\run_dev.ps1 -ServerOnly      # only start the emotion service

  Or double-click run_dev.cmd (Chrome).

  The service opens in its own window. If this script started it, it is
  stopped again when the app exits; use -KeepServer to leave it running.
#>
param(
  [ValidateSet('chrome', 'android', 'phone', 'windows', 'edge')]
  [string]$Device = 'chrome',
  [switch]$ServerOnly,
  [switch]$KeepServer,
  [int]$Port = 8000,
  [int]$TimeoutMinutes = 15
)

$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$serviceDir = Join-Path $root 'emotion_service'
$python = Join-Path $serviceDir '.venv\Scripts\python.exe'
$healthUrl = "http://localhost:$Port/health"

function Test-Service {
  try {
    $r = Invoke-WebRequest -Uri $healthUrl -UseBasicParsing -TimeoutSec 3
    return $r.StatusCode -eq 200
  } catch {
    return $false
  }
}

function Get-WifiAddress {
  $ips = Get-NetIPAddress -AddressFamily IPv4 -ErrorAction SilentlyContinue |
    Where-Object {
      $_.IPAddress -notlike '127.*' -and $_.IPAddress -notlike '169.254.*' -and
      $_.InterfaceAlias -notmatch 'vEthernet|VirtualBox|VMware|Loopback|WSL'
    }
  $wifi = $ips | Where-Object { $_.InterfaceAlias -match 'Wi-?Fi|Wireless|WLAN' } |
    Select-Object -First 1
  if ($wifi) { return $wifi.IPAddress }
  return ($ips | Select-Object -First 1).IPAddress
}

# ---- 1. Emotion service -------------------------------------------------
$serverProcess = $null
if (Test-Service) {
  Write-Host "Emotion service is already running on port $Port." -ForegroundColor Green
} else {
  if (-not (Test-Path $python)) {
    Write-Host "The emotion service is not installed yet (no $python)." -ForegroundColor Red
    Write-Host 'Install it once, then run this script again:'
    Write-Host '  cd emotion_service'
    Write-Host '  python -m venv .venv'
    Write-Host '  .venv\Scripts\pip install torch --index-url https://download.pytorch.org/whl/cpu'
    Write-Host '  .venv\Scripts\pip install -r requirements.txt'
    exit 1
  }

  Write-Host "Starting the emotion service on port $Port (its own window)..." -ForegroundColor Cyan
  $serverProcess = Start-Process -FilePath $python `
    -ArgumentList '-m', 'uvicorn', 'app.main:app', '--host', '0.0.0.0', '--port', "$Port" `
    -WorkingDirectory $serviceDir -WindowStyle Minimized -PassThru

  Write-Host 'Waiting for it to be ready (the first start loads the AI models and can take a few minutes)' -NoNewline
  $deadline = (Get-Date).AddMinutes($TimeoutMinutes)
  while (-not (Test-Service)) {
    if ($serverProcess.HasExited) {
      Write-Host ''
      Write-Host 'The emotion service stopped while starting. Open its window or run it by hand to see the error:' -ForegroundColor Red
      Write-Host "  cd emotion_service; .venv\Scripts\python.exe -m uvicorn app.main:app --port $Port"
      exit 1
    }
    if ((Get-Date) -gt $deadline) {
      Write-Host ''
      Write-Host "The emotion service did not answer within $TimeoutMinutes minutes." -ForegroundColor Red
      exit 1
    }
    Write-Host '.' -NoNewline
    Start-Sleep -Seconds 2
  }
  Write-Host ''
  Write-Host 'Emotion service is ready.' -ForegroundColor Green
}

if ($ServerOnly) {
  Write-Host "Service URL: http://localhost:$Port  (health: $healthUrl)"
  exit 0
}

# ---- 2. Flutter app -----------------------------------------------------
$flutterArgs = @('run')
switch ($Device) {
  'chrome'  { $flutterArgs += @('-d', 'chrome') }
  'edge'    { $flutterArgs += @('-d', 'edge') }
  'windows' { $flutterArgs += @('-d', 'windows') }
  'android' { }  # the emulator reaches this PC at 10.0.2.2 automatically
  'phone' {
    $ip = Get-WifiAddress
    if (-not $ip) {
      Write-Host 'Could not find this PC''s Wi-Fi address. Run ipconfig and pass it by hand.' -ForegroundColor Red
      exit 1
    }
    Write-Host "Phone will use the emotion service at http://${ip}:$Port (phone must be on the same Wi-Fi)." -ForegroundColor Cyan
    $flutterArgs += "--dart-define=EMOTION_API_URL=http://${ip}:$Port"
  }
}

Write-Host "flutter $($flutterArgs -join ' ')" -ForegroundColor Cyan
Push-Location $root
try {
  & flutter @flutterArgs
} finally {
  Pop-Location
  if ($serverProcess -and -not $KeepServer -and -not $serverProcess.HasExited) {
    Write-Host 'Stopping the emotion service...' -ForegroundColor Cyan
    Stop-Process -Id $serverProcess.Id -Force -ErrorAction SilentlyContinue
  }
}
